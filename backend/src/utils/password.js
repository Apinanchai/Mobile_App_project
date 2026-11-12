const argon2 = require('argon2');

// OWASP-recommended argon2id baseline (m = 19 MiB, t = 2, p = 1)
const ARGON_OPTS = { type: argon2.argon2id, memoryCost: 19456, timeCost: 2, parallelism: 1 };

const hashPassword = (plain) => argon2.hash(plain, ARGON_OPTS);

/** Never throws: a malformed hash simply counts as "no match". */
async function verifyPassword(hash, plain) {
  try {
    return await argon2.verify(hash, plain);
  } catch {
    return false;
  }
}

// Used when a username doesn't exist, so a failed login takes about the same
// time either way (prevents guessing which usernames exist).
let dummyHashPromise;
const getDummyHash = () => (dummyHashPromise ||= hashPassword('dummy-password-0'));

module.exports = { ARGON_OPTS, hashPassword, verifyPassword, getDummyHash };
