#![no_std]
//! A fungible token from OpenZeppelin stellar-tokens, with Certora rules in
//! `certora.rs`.

use soroban_sdk::{contract, contractimpl, Address, Env, MuxedAddress, String};
use stellar_tokens::fungible::{Base, FungibleToken};

#[cfg(feature = "certora")]
mod certora;

#[contract]
pub struct Token;

#[contractimpl]
impl Token {
    pub fn __constructor(e: &Env, owner: Address, initial_supply: i128) {
        Base::set_metadata(e, 7, String::from_str(e, "Token"), String::from_str(e, "TKN"));
        Base::mint(e, &owner, initial_supply);
    }
}

#[contractimpl(contracttrait)]
impl FungibleToken for Token {
    type ContractType = Base;
}
