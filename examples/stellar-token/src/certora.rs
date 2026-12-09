//! Certora rules for the token.

use cvlr::{cvlr_assert, cvlr_assume, cvlr_satisfy};
use cvlr_soroban::nondet_address;
use cvlr_soroban_derive::rule;
use soroban_sdk::{Env, MuxedAddress};
use stellar_tokens::fungible::FungibleToken;

use crate::Token;

/// A transfer can finish. The expected result is Verified. If this rule
/// fails, no path reaches the end of `transfer`, and the results of the
/// other rules are not correct.
#[rule]
pub fn transfer_can_finish(e: Env, amount: i128) {
    let from = nondet_address();
    let to = nondet_address();
    cvlr_assume!(from != to && amount > 0);

    Token::transfer(&e, from, MuxedAddress::from(to), amount);

    cvlr_satisfy!(true);
}

/// A transfer between two different accounts moves `amount` from `from` to
/// `to`. The expected result is Verified.
#[rule]
pub fn transfer_moves_amount(e: Env, amount: i128) {
    let from = nondet_address();
    let to = nondet_address();
    cvlr_assume!(from != to);
    let from_before = Token::balance(&e, from.clone());
    let to_before = Token::balance(&e, to.clone());

    Token::transfer(&e, from.clone(), MuxedAddress::from(to.clone()), amount);

    cvlr_assert!(Token::balance(&e, from) == from_before - amount);
    cvlr_assert!(Token::balance(&e, to) == to_before + amount);
}

/// A wrong rule: a transfer of a positive amount does not change the balance
/// of `from`. The expected result is Violated.
#[rule]
pub fn transfer_keeps_balance(e: Env, amount: i128) {
    let from = nondet_address();
    let to = nondet_address();
    cvlr_assume!(from != to && amount > 0);
    let from_before = Token::balance(&e, from.clone());

    Token::transfer(&e, from.clone(), MuxedAddress::from(to), amount);

    cvlr_assert!(Token::balance(&e, from) == from_before);
}
