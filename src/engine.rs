use crate::{model::load, streaming::dictate};
use std::{
    sync::{
        Arc, Mutex,
        atomic::{AtomicBool, Ordering},
        mpsc::*,
    },
    time::{Duration, Instant},
};
type Frame = Option<Vec<f32>>;
struct Job {
    id: i32,
    rx: Receiver<Frame>,
    cancel: Arc<AtomicBool>,
}
struct Input {
    tx: Sender<Frame>,
    cancel: Arc<AtomicBool>,
}
static INPUT: Mutex<Option<Input>> = Mutex::new(None);
struct Worker {
    tx: Sender<Option<Job>>,
    thread: std::thread::JoinHandle<()>,
}
static WORK: Mutex<Option<Worker>> = Mutex::new(None);
const IDLE: Duration = Duration::from_secs(900);

pub(crate) fn boot(cb: impl Fn(i32, &str) + Send + 'static) {
    let mut work = WORK.lock().unwrap();
    let worker_state = work.get_or_insert_with(|| {
        let (tx, rx) = channel();
        let thread = std::thread::spawn(move || worker(rx, cb, IDLE));
        Worker { tx, thread }
    });
    let _ = worker_state.tx.send(None);
}

pub(crate) fn shutdown_engine() {
    cancel_audio();
    if let Some(Worker { tx, thread }) = WORK.lock().unwrap().take() {
        drop(tx);
        let _ = thread.join();
    }
}
fn worker(rx: Receiver<Option<Job>>, cb: impl Fn(i32, &str) + Send + 'static, idle: Duration) {
    transcribe_cpp::disable_logging();
    let mut session = None;
    loop {
        let job = match rx.recv_timeout(idle) {
            Ok(v) => v,
            Err(RecvTimeoutError::Timeout) => {
                session = None;
                cb(0, "Unloaded");
                continue;
            }
            Err(_) => return,
        };
        if job.is_none() {
            session = None
        }
        if session.is_none() {
            cb(0, "Loading");
            let start = Instant::now();
            match load() {
                Ok(s) => {
                    cb(
                        0,
                        &format!(
                            "{} · {:.2}s load",
                            match s.model().backend().as_str() {
                                b if b.starts_with("MTL") => format!("Metal ({b})"),
                                b => b.to_string(),
                            },
                            start.elapsed().as_secs_f32()
                        ),
                    );
                    session = Some(s)
                }
                Err(e) => {
                    cb(job.as_ref().map_or(-1, |j| -j.id), &e);
                    continue;
                }
            }
        }
        if let Some(j) = job {
            match dictate(session.as_mut().unwrap(), &j.rx, &j.cancel) {
                Ok(Some(s)) => cb(j.id, &s),
                Ok(None) => (),
                Err(e) => {
                    session = None;
                    cb(-j.id, &format!("Inference failed ({e}). Record again."))
                }
            }
        }
    }
}

pub(crate) fn begin_audio(id: i32) {
    let (tx, rx) = channel();
    let cancel = Arc::new(AtomicBool::new(false));
    *INPUT.lock().unwrap() = Some(Input {
        tx,
        cancel: cancel.clone(),
    });
    let _ = WORK
        .lock()
        .unwrap()
        .as_ref()
        .unwrap()
        .tx
        .send(Some(Job { id, rx, cancel }));
}
pub(crate) fn samples(data: &[f32]) {
    if let Some(i) = INPUT.lock().unwrap().as_ref() {
        let _ = i.tx.send(Some(data.to_vec()));
    }
}
pub(crate) fn finish_audio() {
    if let Some(i) = INPUT.lock().unwrap().take() {
        let _ = i.tx.send(None);
    }
}
pub(crate) fn cancel_audio() {
    if let Some(i) = INPUT.lock().unwrap().take() {
        i.cancel.store(true, Ordering::Release);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    #[ignore = "requires local model"]
    fn idle_unload() {
        assert_eq!(IDLE.as_secs(), 900);
        let (out, events) = channel();
        let event = move |_: i32, s: &str| {
            let _ = out.send(s.to_owned());
        };
        let (tx, rx) = channel();
        let thread = std::thread::spawn(move || worker(rx, event, Duration::from_millis(100)));
        tx.send(None).unwrap();
        assert_eq!(events.recv().unwrap(), "Loading");
        assert!(events.recv().unwrap().ends_with("s load"));
        assert_eq!(events.recv().unwrap(), "Unloaded");
        drop(tx);
        thread.join().unwrap();
    }
    #[test]
    #[ignore = "requires local model"]
    fn smoke() {
        let start = Instant::now();
        let (tx, rx) = channel();
        let j = Job {
            id: 2,
            rx,
            cancel: Arc::default(),
        };
        tx.send(Some(vec![0.; 800])).unwrap();
        tx.send(None).unwrap();
        let mut s = load().unwrap();
        eprintln!("{} ready {:?}", s.model().backend(), start.elapsed());
        assert!(dictate(&mut s, &j.rx, &j.cancel).unwrap().is_some());
        j.cancel.store(true, Ordering::Release);
        assert!(dictate(&mut s, &j.rx, &j.cancel).unwrap().is_none());
        for seconds in [10, 30] {
            let (tx, rx) = channel();
            let j = Job {
                id: 3,
                rx,
                cancel: Arc::default(),
            };
            let started = Instant::now();
            let producer = std::thread::spawn(move || {
                for _ in 0..seconds * 10 {
                    std::thread::sleep(Duration::from_millis(100));
                    tx.send(Some(
                        (0..1600).map(|i| (i as f32 * 0.1).sin() * 0.05).collect(),
                    ))
                    .unwrap();
                }
                let stop = Instant::now();
                tx.send(None).unwrap();
                stop
            });
            assert!(dictate(&mut s, &j.rx, &j.cancel).unwrap().is_some());
            eprintln!(
                "{seconds}s elapsed {:?}, stop to text {:?}",
                started.elapsed(),
                producer.join().unwrap().elapsed()
            );
        }
    }
}
