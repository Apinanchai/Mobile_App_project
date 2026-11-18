// Unit tests for input validation — pure functions, no database.
const { validateRegister, validateLogin, validateChangePassword, usernameFromEmail } = require('../../src/validators/authValidator');
const { validateReport } = require('../../src/controllers/reportController');
const { validateText } = require('../../src/controllers/socialController');
const { validateRecipe } = require('../../src/validators/recipeValidator');
const { Checker, parseId, parseIdList, parsePaging } = require('../../src/validators/helpers');
const AppError = require('../../src/utils/AppError');

/** Run fn, expect a 400 AppError, return its details. */
function detailsOf(fn) {
  try {
    fn();
  } catch (err) {
    expect(err).toBeInstanceOf(AppError);
    expect(err.status).toBe(400);
    return err.details || {};
  }
  throw new Error('expected a validation error');
}

describe('validateRegister', () => {
  const ok = {
    username: 'Chanan_01', email: ' Chanan@Lamduan.MFU.ac.th ', displayName: ' Chanan ',
    password: 'abc12345', confirmPassword: 'abc12345', acceptTerms: true,
  };

  test('accepts valid input and normalises username / email / name', () => {
    expect(validateRegister(ok)).toEqual({
      username: 'chanan_01', email: 'chanan@lamduan.mfu.ac.th', displayName: 'Chanan', password: 'abc12345',
    });
  });

  test('ignores fields it does not know (e.g. role)', () => {
    expect(validateRegister({ ...ok, role: 'admin' })).not.toHaveProperty('role');
  });

  test.each([
    ['ab', 'too short'],
    ['a'.repeat(31), 'too long'],
    ['has space', 'space'],
    ['ไทย', 'Thai letters'],
    ['bad-dash', 'dash'],
  ])('rejects username %p (%s)', (username) => {
    expect(detailsOf(() => validateRegister({ ...ok, username }))).toHaveProperty('username');
  });

  test.each(['plain', 'a@b', 'a@b.c', '@lamduan.mfu.ac.th'])('rejects email %p', (email) => {
    expect(detailsOf(() => validateRegister({ ...ok, email }))).toHaveProperty('email');
  });

  test.each([
    ['short1', 'shorter than 8'],
    ['abcdefgh', 'no digit'],
    ['12345678', 'no letter'],
  ])('rejects password %p (%s)', (password) => {
    const d = detailsOf(() => validateRegister({ ...ok, password, confirmPassword: password }));
    expect(d).toHaveProperty('password');
  });

  test('confirmPassword must match', () => {
    expect(detailsOf(() => validateRegister({ ...ok, confirmPassword: 'abc99999' }))).toHaveProperty('confirmPassword');
  });

  test('acceptTerms is optional, but if sent it must be exactly true', () => {
    expect(detailsOf(() => validateRegister({ ...ok, acceptTerms: 'yes' }))).toHaveProperty('acceptTerms');
    const { acceptTerms, ...noTerms } = ok;
    expect(() => validateRegister(noTerms)).not.toThrow();
  });

  test('reports every bad field at once (username is optional)', () => {
    const d = detailsOf(() => validateRegister({}));
    expect(Object.keys(d).sort()).toEqual(
      ['displayName', 'email', 'password'].sort()
    );
  });

  test('username may be left out (the app registers with email only)', () => {
    const { username, ...noUsername } = ok;
    expect(validateRegister(noUsername).username).toBeNull();
  });
});

describe('validateLogin (username OR email)', () => {
  test('username: trimmed and lowercased', () => {
    expect(validateLogin({ username: '  ADMIN ', password: 'Password123' }))
      .toEqual({ identifier: 'admin', byEmail: false, password: 'Password123' });
  });

  test('email field (what the Flutter login form sends)', () => {
    expect(validateLogin({ email: ' Chanan@Lamduan.MFU.ac.th', password: 'Password123' }))
      .toEqual({ identifier: 'chanan@lamduan.mfu.ac.th', byEmail: true, password: 'Password123' });
  });

  test('an email typed into the username box still counts as email', () => {
    expect(validateLogin({ username: 'chanan@lamduan.mfu.ac.th', password: 'Password123' }).byEmail).toBe(true);
  });

  test('requires an identifier and a password of at least 8 chars', () => {
    const d = detailsOf(() => validateLogin({ username: ' ', password: '1234567' }));
    expect(d).toHaveProperty('username');
    expect(d).toHaveProperty('password');
    expect(detailsOf(() => validateLogin({ email: '', password: 'Password123' }))).toHaveProperty('email');
  });
});

describe('usernameFromEmail', () => {
  test.each([
    ['Chanan.K@lamduan.mfu.ac.th', 'chanan.k'],
    ['ploy+test@gmail.com', 'ploytest'],
    ['ab@x.com', 'userab'],
    ['สมชาย@x.com', 'user'],
    [`${'a'.repeat(40)}@x.com`, 'a'.repeat(24)],
  ])('%p -> %p', (email, expected) => {
    expect(usernameFromEmail(email)).toBe(expected);
  });
});

describe('validateChangePassword', () => {
  test('valid input passes', () => {
    expect(validateChangePassword({ currentPassword: 'Password123', newPassword: 'NewPass456', confirmPassword: 'NewPass456' }))
      .toEqual({ currentPassword: 'Password123', newPassword: 'NewPass456' });
  });

  test('new password must be strong, different and confirmed', () => {
    expect(detailsOf(() => validateChangePassword({ currentPassword: 'x', newPassword: 'weak', confirmPassword: 'weak' })))
      .toHaveProperty('newPassword');
    expect(detailsOf(() => validateChangePassword({ currentPassword: 'Same1234', newPassword: 'Same1234', confirmPassword: 'Same1234' })))
      .toHaveProperty('newPassword');
    expect(detailsOf(() => validateChangePassword({ currentPassword: 'Old12345', newPassword: 'New12345', confirmPassword: 'Nope1234' })))
      .toHaveProperty('confirmPassword');
  });
});

describe('validateRecipe', () => {
  const ok = {
    title: '  ข้าวไข่ข้น  ', description: '', categoryId: '1', equipmentIds: [1, 1, 3],
    cookTimeMin: 10, costBaht: '35.555', servings: 1,
    ingredients: [{ name: ' ไข่ไก่ ', amount: ' 2 ฟอง ' }],
    steps: [{ title: 'ขั้น B', instruction: 'ทำ B' }, { title: 'ขั้น A', instruction: 'ทำ A' }],
  };

  test('accepts and cleans a valid recipe', () => {
    const r = validateRecipe(ok);
    expect(r.title).toBe('ข้าวไข่ข้น');
    expect(r.description).toBeNull();          // empty optional -> null
    expect(r.categoryId).toBe(1);              // "1" -> 1
    expect(r.costBaht).toBe(35.56);            // rounded to 2 decimals
    expect(r.equipmentIds).toEqual([1, 3]);    // duplicates removed
    expect(r.ingredients).toEqual([{ name: 'ไข่ไก่', amount: '2 ฟอง' }]);
    expect(r.steps.map((s) => s.title)).toEqual(['ขั้น B', 'ขั้น A']); // array order kept
  });

  test('isEasy ("ทำง่าย") is optional, accepts booleans / "true" / "false"', () => {
    expect(validateRecipe(ok).isEasy).toBe(false);
    expect(validateRecipe({ ...ok, isEasy: true }).isEasy).toBe(true);
    expect(validateRecipe({ ...ok, isEasy: 'false' }).isEasy).toBe(false);
    expect(detailsOf(() => validateRecipe({ ...ok, isEasy: 'maybe' }))).toHaveProperty('isEasy');
  });

  test('counts Thai characters correctly for the 80-char title limit', () => {
    expect(validateRecipe({ ...ok, title: 'ก'.repeat(80) }).title).toHaveLength(80);
    expect(detailsOf(() => validateRecipe({ ...ok, title: 'ก'.repeat(81) }))).toHaveProperty('title');
  });

  test.each([
    ['cookTimeMin', 0], ['cookTimeMin', 601], ['cookTimeMin', 1.5],
    ['servings', 0], ['servings', 51], ['costBaht', -1], ['costBaht', 'abc'],
  ])('rejects %s = %p', (field, value) => {
    expect(detailsOf(() => validateRecipe({ ...ok, [field]: value }))).toHaveProperty(field);
  });

  test('needs at least one equipment, ingredient and step', () => {
    const d = detailsOf(() => validateRecipe({ ...ok, equipmentIds: [], ingredients: [], steps: [] }));
    expect(d).toHaveProperty('equipmentIds');
    expect(d).toHaveProperty('ingredients');
    expect(d).toHaveProperty('steps');
  });

  test('points at the exact bad ingredient / step', () => {
    const d = detailsOf(() => validateRecipe({
      ...ok,
      ingredients: [{ name: 'ไข่', amount: '1' }, { name: '', amount: '' }],
      steps: [{ title: 'x', instruction: '' }],
    }));
    expect(d).toHaveProperty(['ingredients[1].name']);
    expect(d).toHaveProperty(['ingredients[1].amount']);
    expect(d).toHaveProperty(['steps[0].instruction']);
  });

  test('limits the number of ingredients and steps', () => {
    const many = (n, mk) => Array.from({ length: n }, (_, i) => mk(i));
    expect(detailsOf(() => validateRecipe({ ...ok, ingredients: many(51, (i) => ({ name: `x${i}`, amount: '1' })) })))
      .toHaveProperty('ingredients');
    expect(detailsOf(() => validateRecipe({ ...ok, steps: many(31, (i) => ({ title: `s${i}`, instruction: 'x' })) })))
      .toHaveProperty('steps');
  });
});

describe('helpers', () => {
  test('parseId accepts positive integers only (otherwise 404)', () => {
    expect(parseId('7')).toBe(7);
    for (const bad of ['0', '-1', '1.5', 'abc', '']) {
      expect(() => parseId(bad)).toThrow(expect.objectContaining({ status: 404 }));
    }
  });

  test('parseIdList splits, de-duplicates and drops junk', () => {
    expect(parseIdList('1,3,3,x,-2')).toEqual([1, 3]);
    expect(parseIdList(['2', '2'])).toEqual([2]);
    expect(parseIdList(undefined)).toEqual([]);
  });

  test('parsePaging applies defaults and caps the limit at 50', () => {
    expect(parsePaging({})).toEqual({ page: 1, limit: 20, offset: 0 });
    expect(parsePaging({ page: '3', limit: '10' })).toEqual({ page: 3, limit: 10, offset: 20 });
    expect(parsePaging({ page: '-5', limit: '999' })).toEqual({ page: 1, limit: 50, offset: 0 });
  });

  test('Checker.oneOf accepts only listed values', () => {
    expect(new Checker({ role: 'admin' }).oneOf('role', ['user', 'admin']).done()).toEqual({ role: 'admin' });
    expect(() => new Checker({ role: 'root' }).oneOf('role', ['user', 'admin']).done()).toThrow(AppError);
  });
});

describe('validateReport (แจ้งปัญหา)', () => {
  test('valid report with an optional linked recipe', () => {
    expect(validateReport({ category: 'recipe', detail: '  ขั้นตอนไม่ครบ  ', recipeId: '6' }))
      .toMatchObject({ category: 'recipe', detail: 'ขั้นตอนไม่ครบ', subject: null, recipeId: 6, commentId: null });
  });

  test('category must be one of the 5 keys', () => {
    expect(detailsOf(() => validateReport({ category: 'spam', detail: 'abcdef' }))).toHaveProperty('category');
  });

  test('detail needs at least 5 characters (same rule as the app)', () => {
    expect(detailsOf(() => validateReport({ category: 'bug', detail: 'พัง' }))).toHaveProperty('detail');
  });

  test('linked ids must be positive integers', () => {
    expect(detailsOf(() => validateReport({ category: 'comment', detail: 'abcdef', commentId: 'x' }))).toHaveProperty('commentId');
  });
});

describe('validateText (comments)', () => {
  test('trims and accepts up to 500 characters', () => {
    expect(validateText({ text: '  อร่อยมาก  ' })).toBe('อร่อยมาก');
    expect(validateText({ text: 'ก'.repeat(500) })).toHaveLength(500);
  });

  test('rejects empty or too long', () => {
    expect(detailsOf(() => validateText({ text: '   ' }))).toHaveProperty('text');
    expect(detailsOf(() => validateText({ text: 'ก'.repeat(501) }))).toHaveProperty('text');
  });
});
