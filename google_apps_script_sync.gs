/**
 * HÙNG MUSIC ACADEMY - ĐỒNG BỘ 2 CHIỀU GOOGLE SHEETS (WEB APP <-> ANDROID)
 * Hướng dẫn cài đặt (chỉ làm 1 lần):
 * 1. Tạo 1 file Google Sheets mới trên Google Drive của bạn.
 * 2. Chọn menu: Tiện ích mở rộng (Extensions) -> Apps Script.
 * 3. Xóa code mặc định, dán toàn bộ code này vào và bấm Lưu (Ctrl+S).
 * 4. Bấm Triển khai (Deploy) -> Tùy chọn triển khai mới (New deployment) -> chọn loại: Ứng dụng web (Web app).
 *    - Thực thi với tư cách: Tôi (Me)
 *    - Ai có quyền truy cập: Bất kỳ ai (Anyone)
 * 5. Bấm Triển khai -> Cấp quyền -> Sao chép URL Ứng dụng web (https://script.google.com/macros/s/.../exec)
 *    và dán vào mục "Đồng bộ Google" trong Cài đặt trên cả Web App và App Android!
 */

const SECRET_KEY = 'hungmusic2026'; // Có thể đổi mã bảo mật này (nhớ nhập giống nhau trên App)
const STATE_SHEET = '_APP_STATE';
const VIEW_SHEET = 'DanhSachHocVien';

function getOrCreateSheet(ss, name) {
  let sh = ss.getSheetByName(name);
  if (!sh) sh = ss.insertSheet(name);
  return sh;
}

function fmtVN(iso) {
  const s = String(iso || '').slice(0, 10);
  const p = s.split('-');
  return p.length === 3 ? (p[2] + '/' + p[1] + '/' + p[0]) : s;
}

function jsonResponse(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}

function doGet(e) {
  try {
    const key = (e && e.parameter && e.parameter.key) ? String(e.parameter.key) : '';
    if (SECRET_KEY && key !== SECRET_KEY) {
      return jsonResponse({ ok: false, error: 'Sai mã bảo mật (Sync Key).' });
    }
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sh = ss.getSheetByName(STATE_SHEET);
    if (!sh) return jsonResponse({ ok: true, state: null });
    const raw = sh.getRange('A1').getValue();
    if (!raw) return jsonResponse({ ok: true, state: null });
    return jsonResponse({ ok: true, state: JSON.parse(raw) });
  } catch (err) {
    return jsonResponse({ ok: false, error: String(err) });
  }
}

function doPost(e) {
  try {
    const body = JSON.parse(e.postData.contents);
    const key = body.key ? String(body.key) : '';
    if (SECRET_KEY && key !== SECRET_KEY) {
      return jsonResponse({ ok: false, error: 'Sai mã bảo mật (Sync Key).' });
    }
    const state = body.state;
    if (!state) return jsonResponse({ ok: false, error: 'Thiếu dữ liệu state.' });

    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const stateSh = getOrCreateSheet(ss, STATE_SHEET);
    stateSh.getRange('A1').setValue(JSON.stringify(state));
    stateSh.getRange('B1').setValue(new Date().toISOString());

    // Tự động cập nhật bảng dễ đọc trên Google Sheets
    const viewSh = getOrCreateSheet(ss, VIEW_SHEET);
    viewSh.clearContents();
    const rows = [[
      'Họ và tên', 'Nhóm gia đình', 'Số HV', 'Khóa học',
      'Bắt đầu', 'Kết thúc', 'Học phí (VNĐ)', 'Tình trạng',
      'Số điện thoại', 'Lịch học', 'Tiến độ giáo trình', 'Ghi chú'
    ]];
    const students = state.students || [];
    students.forEach(function(s) {
      const hc = (s.members && s.members.length) ? s.members.length : 1;
      const sched = ((s.scheduleDays || []).join(', ') + ' ' + (s.scheduleSlot || '')).trim();
      (s.courses || []).forEach(function(c) {
        rows.push([
          s.fullName || '',
          s.isGroup ? (s.groupName || 'Nhóm') : 'Cá nhân',
          hc,
          c.courseName || '',
          fmtVN(c.startDate),
          fmtVN(c.endDate),
          Number(c.tuitionFee || 0),
          c.isPaid ? 'Đã nộp' : 'Chưa nộp',
          s.phone || '',
          sched,
          s.progressNote || '',
          s.notes || ''
        ]);
      });
    });
    viewSh.getRange(1, 1, rows.length, rows[0].length).setValues(rows);
    return jsonResponse({ ok: true, updatedAt: state.updatedAt || new Date().toISOString(), rows: rows.length - 1 });
  } catch (err) {
    return jsonResponse({ ok: false, error: String(err) });
  }
}
