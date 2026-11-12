const { Checker } = require('./helpers');

const MAX_INGREDIENTS = 50;
const MAX_STEPS = 30;

/**
 * Validates the full recipe payload used by both create (POST) and edit (PUT).
 * Screens 10–13: basics + ingredients + steps.
 */
function validateRecipe(body) {
  const b = body || {};
  const c = new Checker(b)
    .string('title', { required: true, min: 1, max: 80, label: 'ชื่อสูตรอาหาร' })
    .string('description', { max: 255, label: 'คำอธิบาย' })
    .string('otherEquipment', { max: 255, label: 'อุปกรณ์อื่น ๆ' })
    .string('tip', { max: 255, label: 'ทิป' })
    .int('categoryId', { required: true, min: 1, max: 255, label: 'ประเภท' })
    .int('cookTimeMin', { required: true, min: 1, max: 600, label: 'เวลา (นาที)' })
    .number('costBaht', { required: true, min: 0, max: 10000, label: 'งบต่อที่ (บาท)' })
    .int('servings', { required: true, min: 1, max: 50, label: 'จำนวนที่' });

  // isEasy: optional "ทำง่าย" tag (true / false / "true" / "false"), default false
  const easy = b.isEasy;
  if (easy === undefined || easy === null || easy === '') c.out.isEasy = false;
  else if (easy === true || easy === 'true' || easy === 1) c.out.isEasy = true;
  else if (easy === false || easy === 'false' || easy === 0) c.out.isEasy = false;
  else c.fail('isEasy', 'ค่า "ทำง่าย" ต้องเป็น true หรือ false');

  // equipmentIds: at least one main appliance
  const eq = b.equipmentIds;
  if (!Array.isArray(eq) || eq.length === 0) {
    c.fail('equipmentIds', 'กรุณาเลือกอุปกรณ์ที่ใช้อย่างน้อย 1 อย่าง');
  } else if (!eq.every((x) => Number.isInteger(x) && x > 0)) {
    c.fail('equipmentIds', 'อุปกรณ์ไม่ถูกต้อง');
  } else {
    c.out.equipmentIds = [...new Set(eq)];
  }

  // ingredients: [{ name, amount }]
  const ing = b.ingredients;
  if (!Array.isArray(ing) || ing.length === 0) {
    c.fail('ingredients', 'กรุณาเพิ่มวัตถุดิบอย่างน้อย 1 รายการ');
  } else if (ing.length > MAX_INGREDIENTS) {
    c.fail('ingredients', `วัตถุดิบต้องไม่เกิน ${MAX_INGREDIENTS} รายการ`);
  } else {
    const cleaned = [];
    ing.forEach((item, i) => {
      const name = typeof item?.name === 'string' ? item.name.trim() : '';
      const amount = typeof item?.amount === 'string' ? item.amount.trim() : '';
      if (!name || [...name].length > 80) c.fail(`ingredients[${i}].name`, 'กรุณากรอกชื่อวัตถุดิบ (ไม่เกิน 80 ตัว)');
      if (!amount || [...amount].length > 30) c.fail(`ingredients[${i}].amount`, 'กรุณาระบุปริมาณ (ไม่เกิน 30 ตัว)');
      cleaned.push({ name, amount });
    });
    c.out.ingredients = cleaned;
  }

  // steps: [{ title, instruction }] — array order = step order
  const steps = b.steps;
  if (!Array.isArray(steps) || steps.length === 0) {
    c.fail('steps', 'กรุณาเพิ่มขั้นตอนอย่างน้อย 1 ขั้นตอน');
  } else if (steps.length > MAX_STEPS) {
    c.fail('steps', `ขั้นตอนต้องไม่เกิน ${MAX_STEPS} ขั้น`);
  } else {
    const cleaned = [];
    steps.forEach((s, i) => {
      const title = typeof s?.title === 'string' ? s.title.trim() : '';
      const instruction = typeof s?.instruction === 'string' ? s.instruction.trim() : '';
      if (!title || [...title].length > 80) c.fail(`steps[${i}].title`, 'กรุณากรอกหัวข้อขั้นตอน (ไม่เกิน 80 ตัว)');
      if (!instruction || [...instruction].length > 2000) c.fail(`steps[${i}].instruction`, 'กรุณากรอกวิธีทำ (ไม่เกิน 2000 ตัว)');
      cleaned.push({ title, instruction });
    });
    c.out.steps = cleaned;
  }

  return c.done();
}

module.exports = { validateRecipe };
