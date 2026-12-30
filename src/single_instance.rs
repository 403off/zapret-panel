use std::ffi::OsStr;
use std::os::windows::ffi::OsStrExt;
use std::ptr;

/// Per-user named event the first instance listens on. A second launch signals
/// it so the running instance can restore its own Slint window (calling
/// `ui.show()` on the UI thread) instead of the second process poking the
/// native window with Win32 `ShowWindow`, which would reveal a blank frame
/// after Slint had hidden it to the tray.
pub fn show_event_name() -> String {
    format!(
        "Local\\zapret-panel-show-window-{}-{}",
        std::env::var("USERDOMAIN").unwrap_or_default(),
        std::env::var("USERNAME").unwrap_or_default()
    )
}

/// Holder for the named show event while the first instance starts up. Keeps
/// the event object alive so a second launch arriving before the listener is
/// attached can still signal it (the auto-reset event stays signaled until
/// consumed).
pub struct ShowEvent {
    handle: *mut std::ffi::c_void,
}

unsafe impl Send for ShowEvent {}
unsafe impl Sync for ShowEvent {}

impl ShowEvent {
    pub fn new(name: &str) -> Result<Self, &'static str> {
        let mut name_w: Vec<u16> = OsStr::new(name).encode_wide().collect();
        name_w.push(0);
        // Auto-reset event, initially non-signaled.
        let handle = unsafe { CreateEventW(ptr::null_mut(), 0, 0, name_w.as_ptr()) };
        if handle.is_null() {
            return Err("Failed to create show event");
        }
        Ok(Self { handle })
    }

    /// Block until the event is signaled (or the wait fails).
    fn wait(&self) -> bool {
        unsafe { WaitForSingleObject(self.handle, INFINITE) == WAIT_OBJECT_0 }
    }
}

impl Drop for ShowEvent {
    fn drop(&mut self) {
        if !self.handle.is_null() {
            unsafe {
                CloseHandle(self.handle);
            }
        }
    }
}

/// Ask the already-running instance to restore and focus its window.
/// Returns false when the event does not exist (or cannot be signaled).
pub fn signal_show_window(event_name: &str) -> bool {
    let mut name_w: Vec<u16> = OsStr::new(event_name).encode_wide().collect();
    name_w.push(0);
    unsafe {
        let handle = OpenEventW(EVENT_MODIFY_STATE, 0, name_w.as_ptr());
        if handle.is_null() {
            return false;
        }
        let signaled = SetEvent(handle) != 0;
        CloseHandle(handle);
        signaled
    }
}

/// Listen for `signal_show_window` from a later launch and invoke `on_show`
/// (on a background thread) each time. Auto-reset means every launch wakes the
/// listener once.
pub fn spawn_show_listener(
    event_name: &str,
    on_show: impl Fn() + Send + 'static,
) -> Result<(), &'static str> {
    let event = ShowEvent::new(event_name).map_err(|_| "Failed to open show event")?;
    std::thread::Builder::new()
        .name("zapret-panel-show-window".into())
        .spawn(move || {
            while event.wait() {
                on_show();
            }
            // `event` is dropped here, closing the handle when the wait fails.
        })
        .map_err(|_| "Failed to start show listener")?;
    Ok(())
}

#[link(name = "kernel32")]
extern "system" {
    fn CreateMutexW(
        lpMutexAttributes: *mut std::ffi::c_void,
        bInitialOwner: i32,
        lpName: *const u16,
    ) -> *mut std::ffi::c_void;
    fn CreateEventW(
        lpEventAttributes: *mut std::ffi::c_void,
        bManualReset: i32,
        bInitialState: i32,
        lpName: *const u16,
    ) -> *mut std::ffi::c_void;
    fn OpenEventW(
        dwDesiredAccess: u32,
        bInheritHandle: i32,
        lpName: *const u16,
    ) -> *mut std::ffi::c_void;
    fn SetEvent(hEvent: *mut std::ffi::c_void) -> i32;
    fn WaitForSingleObject(hHandle: *mut std::ffi::c_void, dwMilliseconds: u32) -> u32;
    fn CloseHandle(hObject: *mut std::ffi::c_void) -> i32;
    fn GetLastError() -> u32;
}

const ERROR_ALREADY_EXISTS: u32 = 183;
const EVENT_MODIFY_STATE: u32 = 0x0002;
const WAIT_OBJECT_0: u32 = 0;
const INFINITE: u32 = 0xFFFF_FFFF;

pub struct SingleInstance {
    handle: *mut std::ffi::c_void,
}

unsafe impl Send for SingleInstance {}
unsafe impl Sync for SingleInstance {}

impl SingleInstance {
    pub fn new(name: &str) -> Result<Self, &'static str> {
        let mut name_w: Vec<u16> = OsStr::new(name).encode_wide().collect();
        name_w.push(0);

        let handle = unsafe { CreateMutexW(ptr::null_mut(), 1, name_w.as_ptr()) };
        if handle.is_null() {
            return Err("Failed to create mutex");
        }

        let err = unsafe { GetLastError() };
        if err == ERROR_ALREADY_EXISTS {
            unsafe {
                CloseHandle(handle);
            }
            return Err("Already running");
        }

        Ok(Self { handle })
    }
}

impl Drop for SingleInstance {
    fn drop(&mut self) {
        if !self.handle.is_null() {
            unsafe {
                CloseHandle(self.handle);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicUsize, Ordering};
    use std::sync::Arc;

    #[test]
    fn show_signal_wakes_listener_once_per_signal() {
        let name = format!(
            "Local\\zapret-panel-show-test-{}-{}",
            std::process::id(),
            std::thread::current().name().unwrap_or("test")
        );
        let event = ShowEvent::new(&name).unwrap();
        let hits = Arc::new(AtomicUsize::new(0));
        let hits_cb = hits.clone();
        spawn_show_listener(&name, move || {
            hits_cb.fetch_add(1, Ordering::SeqCst);
        })
        .unwrap();

        assert!(signal_show_window(&name));
        let deadline = std::time::Instant::now() + std::time::Duration::from_secs(2);
        while hits.load(Ordering::SeqCst) < 1 && std::time::Instant::now() < deadline {
            std::thread::sleep(std::time::Duration::from_millis(10));
        }
        assert_eq!(hits.load(Ordering::SeqCst), 1);

        // Auto-reset: the second signal wakes the listener again.
        assert!(signal_show_window(&name));
        let deadline = std::time::Instant::now() + std::time::Duration::from_secs(2);
        while hits.load(Ordering::SeqCst) < 2 && std::time::Instant::now() < deadline {
            std::thread::sleep(std::time::Duration::from_millis(10));
        }
        assert_eq!(hits.load(Ordering::SeqCst), 2);
        drop(event);
    }
}
