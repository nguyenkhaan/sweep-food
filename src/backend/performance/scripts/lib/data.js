// Dữ liệu đầu vào dùng chung cho các journey.
// Tên và mã nguyên liệu lấy từ catalog thật (master_ingredients.source_code).

const I = {
  caChua: { name: 'Cà chua', code: '4005' },
  toi: { name: 'Tỏi', code: '4103' },
  hanhLa: { name: 'Hành lá (hành hoa)', code: '4038' },
  hanhTim: { name: 'Hành tím (hành củ, hành khô)', code: '4037' },
  hanhTay: { name: 'Hành tây', code: '4039' },
  gung: { name: 'Gừng', code: '13003' },
  caRot: { name: 'Cà rốt', code: '4007' },
  sa: { name: 'Sả', code: '13024' },
  ot: { name: 'Ớt tươi', code: '13039' },
  rauMui: { name: 'Rau mùi', code: '4081' },
  baChi: { name: 'Thịt ba chỉ (ba rọi) heo', code: '7018' },
  boNac: { name: 'Thịt bò nạc', code: '7003' },
  heoNac: { name: 'Thịt nạc heo (lợn)', code: '7017' },
  heoXay: { name: 'Thịt heo xay (nửa nạc nửa mỡ)', code: '20441' },
  suonHeo: { name: 'Sườn heo (xương heo)', code: '7053' },
  tom: { name: 'Tôm biển', code: '8051' },
  trung: { name: 'Trứng gà', code: '9001' },
  dauPhu: { name: 'Đậu phụ (đậu hũ)', code: '3025' },
  dua: { name: 'Dứa ta', code: '5014' },
  chanh: { name: 'Chanh', code: '5003' },
  otChuong: { name: 'Ớt chuông (ớt ngọt xanh/đỏ/vàng)', code: '20014' },
  nuocMam: { name: 'Nước mắm', code: '13017', is_staple: true },
  duong: { name: 'Đường (đường kính)', code: '12014', is_staple: true },
  muoi: { name: 'Muối ăn', code: '13005', is_staple: true },
  dauAn: { name: 'Dầu ăn (dầu thực vật)', code: '6002', is_staple: true },
};

const item = (ing, quantityG, hoursToExpire) => ({
  name: ing.name,
  code: ing.code,
  quantity_g: quantityG,
  ...(hoursToExpire !== undefined ? { hours_to_expire: hoursToExpire } : {}),
  ...(ing.is_staple ? { is_staple: true } : {}),
});

const STAPLES = [item(I.nuocMam, 500), item(I.duong, 500), item(I.muoi, 500), item(I.dauAn, 1000)];

/** Các bộ "tủ lạnh" khác nhau để recommendation không luôn nhận cùng một input. */
export const PANTRIES = [
  [item(I.baChi, 500, 24), item(I.caChua, 300, 48), item(I.hanhLa, 100, 24), ...STAPLES],
  [item(I.boNac, 400, 12), item(I.hanhTay, 200), item(I.toi, 50), item(I.otChuong, 200, 72)],
  [item(I.tom, 300, 10), item(I.caChua, 200), item(I.dua, 300, 48), item(I.rauMui, 50, 24), ...STAPLES],
  [item(I.trung, 300), item(I.caChua, 400, 36), item(I.hanhLa, 50)],
  [item(I.suonHeo, 600, 24), item(I.caRot, 300), item(I.hanhTim, 50), ...STAPLES],
  [item(I.heoXay, 300, 18), item(I.dauPhu, 400, 24), item(I.caChua, 200), item(I.hanhLa, 50)],
  [item(I.dauPhu, 500, 24), item(I.sa, 100), item(I.ot, 30), item(I.toi, 30)],
  [item(I.heoNac, 400, 30), item(I.gung, 50), item(I.hanhTim, 50), ...STAPLES],
  [item(I.boNac, 300, 20), item(I.caRot, 200), item(I.hanhTay, 200), item(I.toi, 30), item(I.chanh, 100)],
  [item(I.tom, 250, 8), item(I.trung, 200), item(I.hanhLa, 50), item(I.otChuong, 150)],
  [item(I.baChi, 400), item(I.trung, 300, 72), item(I.nuocMam, 200, undefined), item(I.duong, 200)],
  [item(I.caChua, 500, 12), item(I.caRot, 300, 24), item(I.hanhTay, 300, 48), item(I.dauPhu, 300, 12)],
];

/** Từ khóa tìm kiếm nguyên liệu và công thức giống người dùng thật. */
export const INGREDIENT_QUERIES = ['thịt', 'cà', 'hành', 'tôm', 'trứng', 'rau', 'bò', 'đậu', 'gà', 'cá'];
export const RECIPE_QUERIES = ['canh', 'xào', 'kho', 'chiên', 'luộc', 'gà', 'bò', 'cá', 'trứng', 'đậu'];

/** Tên món tự nhập trong shopping list. */
export const SHOPPING_CUSTOM_ITEMS = [
  'k6 rau muống',
  'k6 sữa tươi',
  'k6 bánh mì',
  'k6 nước suối',
  'k6 giấy ăn',
  'k6 trái cây',
];
