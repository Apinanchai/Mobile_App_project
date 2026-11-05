const LookupModel = require('../models/lookupModel');

const LookupController = {
  /** GET /api/lookups — chips for filters and the create-recipe form */
  async all(req, res) {
    const [categories, equipment] = await Promise.all([LookupModel.categories(), LookupModel.equipment()]);
    res.json({ data: { categories, equipment } });
  },
};

module.exports = LookupController;
