use crate::engine;
use std::ffi::{CString, c_char};
type Report = extern "C" fn(i32, *const c_char);
fn report(cb: Report, id: i32, s: &str) {
    let msg = CString::new(s.replace('\0', "")).unwrap();
    cb(id, msg.as_ptr());
}

#[unsafe(no_mangle)]
pub extern "C" fn boot(cb: Report) {
    engine::boot(move |id, s| report(cb, id, s))
}
/// # Safety
/// p points to n valid mono floats for this call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn samples(p: *const f32, n: i32) {
    engine::samples(unsafe { std::slice::from_raw_parts(p, n as usize) });
}
#[unsafe(no_mangle)]
pub extern "C" fn begin_audio(id: i32) {
    engine::begin_audio(id)
}
#[unsafe(no_mangle)]
pub extern "C" fn finish_audio() {
    engine::finish_audio()
}
#[unsafe(no_mangle)]
pub extern "C" fn cancel_audio() {
    engine::cancel_audio()
}
#[unsafe(no_mangle)]
pub extern "C" fn shutdown_engine() {
    engine::shutdown_engine()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicI32, Ordering};

    #[test]
    #[ignore = "requires local model"]
    fn recording_ids_survive_the_bridge() {
        static RESULT: AtomicI32 = AtomicI32::new(0);
        extern "C" fn event(id: i32, _: *const c_char) {
            if id != 0 {
                let _ = RESULT.compare_exchange(0, id, Ordering::SeqCst, Ordering::SeqCst);
            }
        }

        let audio = [0.0; 2400];
        boot(event);
        begin_audio(2);
        unsafe { samples(audio.as_ptr(), audio.len() as i32) };
        cancel_audio();
        begin_audio(3);
        unsafe { samples(audio.as_ptr(), audio.len() as i32) };
        finish_audio();
        shutdown_engine();
        assert_eq!(RESULT.load(Ordering::SeqCst), 3);
    }
}
