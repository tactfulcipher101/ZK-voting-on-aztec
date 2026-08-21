use std::hash::pedersen_hash;

#[test]
fn compute_test_witness() {
    let voter_secret_key: Field = 222;
    let mut current = pedersen_hash([voter_secret_key]);

    // Single-member tree: voter is leaf index 0, every sibling is zero.
    // This must mirror the contract's exact loop: index=0 means every
    // bit is `false`, so cast_vote takes the `else` branch every time:
    // current = pedersen_hash([sibling, current])
    for _ in 0..20 {
        current = pedersen_hash([0, current]);
    }

    println(current);
}
