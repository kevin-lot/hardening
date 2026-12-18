//! The names of rule named-exit (prompts-export/apply-guidelines-generated/rules/named-exit.md).
// hardening-rule: named-exit

/// Names an exit with an error.
pub(crate) trait OrError: Sized {
    /// Gives the `Result` unchanged: the `?` after it returns the error from the function.
    #[must_use]
    fn or_error(self) -> Self;
}

/// Names an exit with `None`.
pub(crate) trait OrNone: Sized {
    /// Gives the `Option` unchanged: the `?` after it returns `None` from the function.
    #[must_use]
    fn or_none(self) -> Self;
}

impl<T> OrNone for Option<T> {
    fn or_none(self) -> Self {
        return self;
    }
}

impl<T, E> OrError for Result<T, E> {
    fn or_error(self) -> Self {
        return self;
    }
}
