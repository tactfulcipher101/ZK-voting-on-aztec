use aztec::macros::aztec;

#[aztec]
pub contract Voting {
    use aztec::{
        macros::{functions::{external, initializer, only_self}, storage::storage},
        state_vars::{Map, PublicImmutable, PublicMutable},
    };
    use std::hash::pedersen_hash;

    global TREE_DEPTH: u32 = 20;

    #[storage]
    struct Storage<Context> {
        merkle_root: PublicImmutable<Field, Context>,
        election_identifier: PublicImmutable<Field, Context>,
        tally: Map<Field, PublicMutable<u64, Context>, Context>,
    }

    #[initializer]
    #[external("public")]
    fn constructor(merkle_root: Field, election_identifier: Field) {
        self.storage.merkle_root.initialize(merkle_root);
        self.storage.election_identifier.initialize(election_identifier);
    }

    #[external("private")]
    fn cast_vote(
        voter_secret_key: Field,
        merkle_path: [Field; TREE_DEPTH],
        merkle_index: Field,
        candidate_selection: Field,
    ) {
        let mut current = pedersen_hash([voter_secret_key]);

        let index_bits: [bool; TREE_DEPTH] = merkle_index.to_le_bits();
        for i in 0..TREE_DEPTH {
            let sibling = merkle_path[i];
            let is_left = index_bits[i];
            current = if is_left {
                pedersen_hash([current, sibling])
            } else {
                pedersen_hash([sibling, current])
            };
        }

        let root = self.storage.merkle_root.read();
        assert(current == root, "not a member of the eligible voter set");

        let election_identifier = self.storage.election_identifier.read();
        let nullifier = pedersen_hash([voter_secret_key, election_identifier]);
        self.context.push_nullifier_unsafe(nullifier);

        self.enqueue_self._increment_tally(candidate_selection);
    }

    #[only_self]
    #[external("public")]
    fn _increment_tally(candidate_selection: Field) {
        let current = self.storage.tally.at(candidate_selection).read();
        self.storage.tally.at(candidate_selection).write(current + 1);
    }

    #[external("public")]
    fn get_tally(candidate_selection: Field) -> u64 {
        self.storage.tally.at(candidate_selection).read()
    }
}
