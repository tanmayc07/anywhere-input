pub(crate) fn clean(text: &str) -> String {
    let mut out = String::new();
    let mut quote = None;
    for token in text.split_whitespace() {
        let word = token.trim_matches(|c: char| ",.!?;:…—–()[]".contains(c));
        if quote.is_none() && (word.eq_ignore_ascii_case("um") || word.eq_ignore_ascii_case("uh")) {
            if token.ends_with(['.', '?', '!']) && !out.is_empty() {
                while out.ends_with([',', ';', ':']) {
                    out.pop();
                }
                if !out.ends_with(['.', '?', '!']) {
                    out.push(token.chars().last().unwrap());
                }
            }
            continue;
        }
        for (i, c) in token.char_indices() {
            if (c == '\'' || c == '’')
                && i > 0
                && token[i + c.len_utf8()..].starts_with(char::is_alphanumeric)
            {
                continue;
            }
            if quote == Some(c) {
                quote = None
            } else if quote.is_none() {
                quote = match c {
                    '“' => Some('”'),
                    '‘' => Some('’'),
                    '"' | '\'' => Some(c),
                    '«' => Some('»'),
                    _ => None,
                }
            }
        }
        if !out.is_empty() {
            out.push(' ')
        }
        out.push_str(token)
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn words() {
        assert_eq!(clean("Um, hello, UH, world! uh..."), "hello, world!");
        assert_eq!(
            clean("“Um, uh” 'uh' \"UM\" drum uh-huh umami"),
            "“Um, uh” 'uh' \"UM\" drum uh-huh umami"
        );
        assert_eq!(clean("Well, um."), "Well.");
    }
}
