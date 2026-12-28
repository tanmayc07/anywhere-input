use transcribe_cpp::{Backend, Model, ModelOptions, Session, SessionOptions};

const ORCA_MODEL: &str = "Library/Application Support/orca/speech-models/parakeet-unified-en-0.6b/parakeet-unified-en-0.6b-Q8_0.gguf";
fn model_path(
    home: &std::path::Path,
    custom: Option<std::path::PathBuf>,
) -> Result<std::path::PathBuf, String> {
    if let Some(path) = custom {
        if !path.is_absolute() || !path.is_file() {
            return Err(
                "Set ANYWHERE_INPUT_MODEL to an existing absolute model path and relaunch.".into(),
            );
        }
        return Ok(path);
    }
    let path = home.join(ORCA_MODEL);
    if !path.is_file() {
        return Err(
            "Orca model missing. Restore the cache or launch with ANYWHERE_INPUT_MODEL.".into(),
        );
    }
    Ok(path)
}

pub(crate) fn load() -> Result<Session, String> {
    let home = std::env::var_os("HOME").ok_or("Missing home directory")?;
    let path = model_path(
        home.as_ref(),
        std::env::var_os("ANYWHERE_INPUT_MODEL").map(Into::into),
    )?;
    let n = std::thread::available_parallelism().map_or(1, |n| n.get() as i32);
    let init = |backend| -> transcribe_cpp::Result<Session> {
        let model = Model::load_with(
            &path,
            &ModelOptions {
                backend,
                ..Default::default()
            },
        )?;
        let caps = model.capabilities()?;
        if !caps.supports_streaming
            || caps.native_sample_rate != 16000
            || (caps.max_audio_ms > 0 && caps.max_audio_ms < 25000)
        {
            return Err(transcribe_cpp::Error::Unsupported(
                "Choose a 16 kHz streaming speech model supporting 25-second spans.".into(),
            ));
        }
        let mut session = model.session_with(&SessionOptions {
            n_threads: n.min((n / 2).clamp(4, 8)),
            ..Default::default()
        })?;
        {
            let mut stream = session.stream(&Default::default(), &Default::default())?;
            stream.feed(&[0.; 24000])?;
        }
        Ok(session)
    };
    init(Backend::Metal).or_else(|metal| {
        init(Backend::Cpu)
            .map_err(|cpu| format!("Metal {metal}, CPU {cpu}. Check model and retry."))
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn custom_model_path() {
        let home = std::path::Path::new("/missing-home");
        let file = std::env::current_exe().unwrap();
        assert_eq!(model_path(home, Some(file.clone())).unwrap(), file);
        assert!(model_path(home, Some("relative.gguf".into())).is_err());
        assert!(model_path(home, Some(home.join("missing.gguf"))).is_err());
        assert!(model_path(home, None).is_err());
    }
}
