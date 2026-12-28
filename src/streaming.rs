use crate::cleanup::clean;
use std::sync::{
    atomic::{AtomicBool, Ordering},
    mpsc::Receiver,
};
use transcribe_cpp::Session;
fn boundary(count: usize, quiet: usize) -> bool {
    count >= 250 || (count >= 200 && quiet >= 4)
}
pub(crate) fn dictate(
    session: &mut Session,
    rx: &Receiver<Option<Vec<f32>>>,
    cancel: &AtomicBool,
) -> transcribe_cpp::Result<Option<String>> {
    let mut result = Vec::new();
    let mut buf = Vec::new();
    let (mut count, mut quiet) = (0, 0);
    // Reborrow the session once per span.
    loop {
        let mut active = session.stream(&Default::default(), &Default::default())?;
        loop {
            if cancel.load(Ordering::Acquire) {
                return Ok(None);
            }
            if buf.len() < 1600 {
                match rx.recv() {
                    Ok(Some(data)) => {
                        buf.extend(data);
                        continue;
                    }
                    Err(_) => return Ok(None),
                    Ok(None) => {
                        if !buf.is_empty() {
                            active.feed(&buf)?;
                        }
                        if count > 0 || !buf.is_empty() {
                            active.finalize()?;
                            result.push(active.text().full);
                        }
                        return Ok(Some(clean(&result.join(" "))));
                    }
                }
            }
            let chunk = &buf[..1600];
            quiet = if chunk.iter().map(|v| v * v).sum::<f32>() < 0.04 {
                quiet + 1
            } else {
                0
            };
            active.feed(chunk)?;
            buf.drain(..1600);
            count += 1;
            if boundary(count, quiet) {
                active.finalize()?;
                result.push(active.text().full);
                count = 0;
                quiet = 0;
                break;
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn spans() {
        assert!(!boundary(199, 5));
        assert!(boundary(200, 4));
        assert!(!boundary(249, 3));
        assert!(boundary(250, 0));
    }
}
