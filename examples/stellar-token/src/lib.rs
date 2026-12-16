#![no_std]
//! A small fungible token with Certora rules in `certora.rs`.
//!
//! OpenZeppelin `stellar-tokens` 0.8.0 is still on soroban-sdk 28, so the
//! example keeps its balances itself.

use soroban_sdk::{contract, contractimpl, contracttype, Address, Env};

#[cfg(feature = "certora")]
mod certora;

#[contracttype]
pub enum DataKey {
    Balance(Address),
}

#[contract]
pub struct Token;

#[contractimpl]
impl Token {
    pub fn __constructor(e: &Env, owner: Address, initial_supply: i128) {
        Self::set_balance(e, &owner, initial_supply);
    }

    pub fn balance(e: &Env, id: Address) -> i128 {
        e.storage().persistent().get(&DataKey::Balance(id)).unwrap_or(0)
    }

    pub fn transfer(e: &Env, from: Address, to: Address, amount: i128) {
        from.require_auth();
        if amount <= 0 {
            panic!("amount must be positive");
        }
        let from_balance = Self::balance(e, from.clone());
        if from_balance < amount {
            panic!("insufficient balance");
        }
        Self::set_balance(e, &from, from_balance - amount);
        let to_balance = Self::balance(e, to.clone());
        Self::set_balance(e, &to, to_balance + amount);
    }

    fn set_balance(e: &Env, id: &Address, amount: i128) {
        e.storage().persistent().set(&DataKey::Balance(id.clone()), &amount);
    }
}
