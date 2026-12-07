/**
 * HÙNG MUSIC ACADEMY - ĐỒNG BỘ 2 CHIỀU AN TOÀN (V3)
 * Tính năng mới:
 * - Chống ghi đè dữ liệu giữa Web và Android bằng kiểm tra phiên bản (syncVersion).
 * - Hỗ trợ kiểm tra kết nối thực tế (action=ping).
 * - Tự động ghi 2 bảng dễ đọc trên Google Sheets: DanhSachHocVien và LichSuGiaoDich.
 */

const SECRET_KEY = 'THAY_MA_BAO_MAT_CUA_BAN_TAI_DAY'; // Đổi thành mã bí mật riêng của bạn (ví dụ: HM@2026!)
const STATE_SHEET = '_APP_STATE';
const VIEW_SHEET = 'DanhSachHocVien';
const TX_SHEET = 'LichSuGiaoDich';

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
    const params = (e && e.parameter) ? e.parameter : {};
    const key = params.key ? String(params.key) : '';
    if (SECRET_KEY && key !== SECRET_KEY) {
      return jsonResponse({ ok: false, error: 'Sai mã bảo mật (Sync Key).' });
    }
    const ss = SpreadsheetApp.getActiveSpreadsheet();
    const sh = ss.getSheetByName(STATE_SHEET);
    const remoteVersion = sh ? (Number(sh.getRange('C1').getValue()) || 0) : 0;
    const remoteUpdatedAt = sh ? String(sh.getRange('B1').getValue() || '') : '';

    if (params.action === 'ping') {
      return jsonResponse({ ok: true, connected: true, syncVersion: remoteVersion, updatedAt: remoteUpdatedAt });
    }

    if (!sh) return jsonResponse({ ok: true, syncVersion: 0, state: null });
    const raw = sh.getRange('A1').getValue();
    if (!raw) return jsonResponse({ ok: true, syncVersion: 0, state: null });
    const state = JSON.parse(raw);
    state.syncVersion = remoteVersion;
    return jsonResponse({ ok: true, syncVersion: remoteVersion, updatedAt: remoteUpdatedAt, state: state });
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
    const remoteVersion = Number(stateSh.getRange('C1').getValue()) || 0;
    const baseVersion = Number(body.baseVersion || 0);
    const force = body.force === true;

    // Chống ghi đè dữ liệu giữa Web và Android
    if (!force && remoteVersion > 0 && baseVersion < remoteVersion) {
      const existingRaw = stateSh.getRange('A1').getValue();
      return jsonResponse({
        ok: false,
        conflict: true,
        error: 'Dữ liệu trên Google đã có phiên bản mới hơn (v' + remoteVersion + '). Hãy tải bản mới nhất về trước để tránh ghi đè!',
        remoteVersion: remoteVersion,
        remoteState: existingRaw ? JSON.parse(existingRaw) : null
      });
    }

    const nextVersion = remoteVersion + 1;
    const nowIso = new Date().toISOString();
    state.syncVersion = nextVersion;
    state.updatedAt = nowIso;
    // Không lưu mã bảo mật vào sheet JSON
    if (state.settings) {
      delete state.settings.googleSyncKey;
    }

    stateSh.getRange('A1').setValue(JSON.stringify(state));
    stateSh.getRange('B1').setValue(nowIso);
    stateSh.getRange('C1').setValue(nextVersion);

    // 1. Bảng DanhSachHocVien
    const viewSh = getOrCreateSheet(ss, VIEW_SHEET);
    viewSh.clearContents();
    const rows = [[
      'Họ và tên', 'Giới tính', 'Nhóm gia đình', 'Số HV', 'Khóa học',
      'Bắt đầu', 'Kết thúc', 'Học phí thực (VNĐ)', 'Giảm (%)', 'Tình trạng',
      'Số điện thoại', 'Lịch học', 'Tiến độ giáo trình', 'Ghi chú'
    ]];
    (state.students || []).forEach(function(s) {
      const hc = (s.members && s.members.length) ? s.members.length : 1;
      const sched = ((s.scheduleDays || []).join(', ') + ' ' + (s.scheduleSlot || '')).trim();
      const genderLabel = s.isGroup ? 'Nhóm' : (s.gender === 'male' ? 'Nam' : 'Nữ');
      (s.courses || []).forEach(function(c) {
        const fee = c.isExempt ? 0 : Math.round((Number(c.tuitionFee) || 0) * (100 - (Number(c.discountPercent) || 0)) / 100);
        rows.push([
          s.fullName || '',
          genderLabel,
          s.isGroup ? (s.groupName || 'Nhóm') : 'Cá nhân',
          hc,
          c.courseName || '',
          fmtVN(c.startDate),
          fmtVN(c.endDate),
          fee,
          c.isExempt ? 100 : (Number(c.discountPercent) || 0),
          c.isExempt ? 'Miễn học phí' : (c.isPaid ? 'Đã nộp' : 'Chưa nộp'),
          s.phone || '',
          sched,
          s.progressNote || '',
          s.notes || ''
        ]);
      });
    });
    viewSh.getRange(1, 1, rows.length, rows[0].length).setValues(rows);

    // 2. Bảng LichSuGiaoDich
    const txSh = getOrCreateSheet(ss, TX_SHEET);
    txSh.clearContents();
    const txRows = [['Thời gian', 'Học viên', 'Khóa học', 'Số tiền (VNĐ)', 'Loại giao dịch', 'Ghi chú']];
    (state.paymentHistory || []).forEach(function(tx) {
      txRows.push([
        String(tx.date || '').replace('T', ' ').slice(0, 16),
        tx.studentName || '',
        tx.courseName || '',
        Number(tx.amount || 0),
        tx.type === 'refund' ? 'Hủy / Hoàn trạng thái' : 'Thu học phí',
        tx.note || ''
      ]);
    });
    txSh.getRange(1, 1, txRows.length, txRows[0].length).setValues(txRows);

    return jsonResponse({ ok: true, syncVersion: nextVersion, updatedAt: nowIso });
  } catch (err) {
    return jsonResponse({ ok: false, error: String(err) });
  }
}
