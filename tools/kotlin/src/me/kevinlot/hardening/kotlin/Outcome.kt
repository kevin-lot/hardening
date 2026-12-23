package me.kevinlot.hardening.kotlin

/** The value of a function, or its failure. */
sealed interface Outcome<out T, out F : Failure> {
    data class Err<out F : Failure>(
        val failure: F,
    ) : Outcome<Nothing, F>

    data class Ok<out T>(
        val value: T,
    ) : Outcome<T, Nothing>
}

/** Why a function has no value: the caller handles it. */
interface Failure {
    val message: String
}
