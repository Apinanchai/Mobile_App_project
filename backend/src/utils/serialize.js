/** Strip internal fields before sending a recipe to a normal user. */
function publicRecipe(r) {
  if (!r) return r;
  const { _authorEmail, _authorRole, ...rest } = r;
  return rest;
}

/** Admin screens (27, 28) also show the owner's email and role. */
function adminRecipe(r) {
  if (!r) return r;
  const { _authorEmail, _authorRole, ...rest } = r;
  return { ...rest, author: { ...rest.author, email: _authorEmail, role: _authorRole } };
}

function paginated(items, total, { page, limit }) {
  return {
    data: items,
    pagination: { page, limit, total, totalPages: Math.max(1, Math.ceil(total / limit)) },
  };
}

module.exports = { publicRecipe, adminRecipe, paginated };
