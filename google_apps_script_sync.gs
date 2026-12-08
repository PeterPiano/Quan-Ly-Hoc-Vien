/**
 * HÙNG MUSIC ACADEMY - ĐỒNG BỘ 2 CHIỀU & CỔNG PHỤ HUYNH (V5.2)
 * - Hỗ trợ Cổng Phụ Huynh tra cứu chỉ-đọc (action=parent_lookup) xác thực bằng SĐT + Mã PIN riêng (mặc định 4 số cuối SĐT).
 * - Chống dò mã PIN bằng bộ giới hạn tốc độ (CacheService).
 * - Tự động lưu bản sao lịch sử mới vào tab _LICH_SU_SAO_LUU mỗi lần đẩy (không ghi đè bản cũ).
 * - Tải về luôn lấy bản mới nhất (syncVersion cao nhất).
 * - Chống ghi đè giữa Web và Android (syncVersion).
 * - Tự động cập nhật bảng DanhSachHocVien và LichSuGiaoDich.
 */

const SECRET_KEY = '123456'; // Đổi thành mã bí mật riêng của bạn
const STATE_SHEET = '_APP_STATE';
const HISTORY_SHEET = '_LICH_SU_SAO_LUU';
const VIEW_SHEET = 'DanhSachHocVien';
const TX_SHEET = 'LichSuGiaoDich';
const PARENT_LOG_SHEET = 'LichSuDangNhapPH';
const MAX_PARENT_LOGS = 500;
const MAX_SNAPSHOTS = 40;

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

function normalizePhone(p) {
  let digits = String(p || '').replace(/\D/g, '');
  if (digits.indexOf('84') === 0 && digits.length >= 11) {
    digits = '0' + digits.slice(2);
  }
  return digits;
}

function jsonResponse(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}

function readChunkedState(sh) {
  const count = Number(sh.getRange('D1').getValue()) || 1;
  const values = sh.getRange(1, 1, count, 1).getValues();
  const raw = values.map(function(r) { return String(r[0] || ''); }).join('');
  if (!raw) return null;
  try {
    return JSON.parse(raw);
  } catch (e) {
    return null;
  }
}

function writeChunkedState(sh, stateObj, nowIso, nextVersion) {
  const str = JSON.stringify(stateObj);
  const chunkSize = 40000;
  const chunks = [];
  for (let i = 0; i < str.length; i += chunkSize) {
    chunks.push([str.slice(i, i + chunkSize)]);
  }
  if (!chunks.length) chunks.push(['']);
  sh.getRange(1, 1, Math.max(chunks.length, 10), 1).clearContent();
  sh.getRange(1, 1, chunks.length, 1).setValues(chunks);
  sh.getRange('B1').setValue(nowIso);
  sh.getRange('C1').setValue(nextVersion);
  sh.getRange('D1').setValue(chunks.length);
}

function appendBackupSnapshot(ss, stateObj, nowIso, nextVersion) {
  const hSh = getOrCreateSheet(ss, HISTORY_SHEET);
  if (hSh.getLastRow() === 0) {
    hSh.appendRow(['Phiên bản', 'Thời gian đẩy', 'Tổng hồ sơ', 'Tổng học viên', 'Ghi chú / Bản sao JSON (tối đa 45.000 ký tự)']);
  }
  const students = stateObj.students || [];
  let headcount = 0;
  students.forEach(function(s) {
    if (!s.isDropped) {
      headcount += (s.members && s.members.length) ? s.members.length : 1;
    }
  });
  const liteState = JSON.parse(JSON.stringify(stateObj));
  (liteState.students || []).forEach(function(s) {
    s.avatarData = '';
    (s.memberProfiles || []).forEach(function(mp) { mp.avatarData = ''; });
  });
  const liteJson = JSON.stringify(liteState);
  hSh.appendRow([
    'v' + nextVersion,
    nowIso.replace('T', ' ').slice(0, 19),
    students.length,
    headcount,
    liteJson.length <= 45000 ? liteJson : ('[Bản sao > 45KB - ' + students.length + ' hồ sơ]')
  ]);
  const totalRows = hSh.getLastRow();
  if (totalRows > MAX_SNAPSHOTS + 1) {
    hSh.deleteRows(2, totalRows - (MAX_SNAPSHOTS + 1));
  }
}


function fmtNowVN() {
  const tz = Session.getScriptTimeZone() || 'Asia/Ho_Chi_Minh';
  return Utilities.formatDate(new Date(), tz, 'dd/MM/yyyy HH:mm');
}

function recordParentLogin(ss, matchedStudents, phone, device) {
  try {
    const sh = getOrCreateSheet(ss, PARENT_LOG_SHEET);
    if (sh.getLastRow() === 0) {
      sh.appendRow(['Thời gian', 'Tên phụ huynh', 'Học viên', 'Số điện thoại', 'Thiết bị']);
    }
    const pNames = [];
    const sNames = [];
    matchedStudents.forEach(function(s) {
      if (s.parentName && pNames.indexOf(s.parentName) === -1) pNames.push(s.parentName);
      if (s.fullName && sNames.indexOf(s.fullName) === -1) sNames.push(s.fullName);
    });
    sh.appendRow([
      fmtNowVN(),
      pNames.join(', '),
      sNames.join('; '),
      phone,
      String(device || 'Điện thoại').slice(0, 40)
    ]);
    const total = sh.getLastRow();
    if (total > MAX_PARENT_LOGS + 1) {
      sh.deleteRows(2, total - (MAX_PARENT_LOGS + 1));
    }
  } catch (e) {
    // Không làm gián đoạn trải nghiệm đăng nhập phụ huynh nếu lỗi ghi log
  }
}

function getParentLoginSummary(ss) {
  const stats = {};
  const logs = [];
  const sh = ss.getSheetByName(PARENT_LOG_SHEET);
  if (!sh || sh.getLastRow() <= 1) {
    return { stats: stats, logs: logs };
  }
  const rows = sh.getRange(2, 1, sh.getLastRow() - 1, 5).getValues();
  rows.forEach(function(r) {
    const at = String(r[0] || '');
    const parentName = String(r[1] || '');
    const studentName = String(r[2] || '');
    const rawPhone = String(r[3] || '');
    const device = String(r[4] || '');
    const p = normalizePhone(rawPhone);
    if (p) {
      if (!stats[p]) stats[p] = { count: 0, lastAt: '', recent: [] };
      stats[p].count += 1;
      stats[p].lastAt = at;
      stats[p].recent.unshift({ at: at, device: device });
      if (stats[p].recent.length > 5) stats[p].recent.length = 5;
    }
    logs.push({ at: at, parentName: parentName, studentName: studentName, phone: rawPhone, device: device });
  });
  logs.reverse();
  return { stats: stats, logs: logs.slice(0, 60) };
}

function handleParentLookup(params) {
  const phone = normalizePhone(params.phone);
  const pin = String(params.pin || '').trim();
  if (!phone || phone.length < 8) {
    return jsonResponse({ ok: false, error: 'Vui lòng nhập số điện thoại hợp lệ.' });
  }
  if (!pin || pin.length < 4) {
    return jsonResponse({ ok: false, error: 'Vui lòng nhập mã PIN (tối thiểu 4 số).' });
  }

  // Giới hạn chống dò mã PIN (tối đa 10 lần sai trong 10 phút)
  const cache = CacheService.getScriptCache();
  const rlKey = 'parent_fail_' + phone;
  const fails = Number(cache.get(rlKey) || 0);
  if (fails >= 10) {
    return jsonResponse({ ok: false, error: 'Bạn đã nhập sai mã PIN quá nhiều lần. Vui lòng thử lại sau 10 phút.' });
  }

  const ss = SpreadsheetApp.getActiveSpreadsheet();
  const sh = ss.getSheetByName(STATE_SHEET);
  if (!sh) return jsonResponse({ ok: false, error: 'Trung tâm chưa đồng bộ dữ liệu lên hệ thống.' });
  const state = readChunkedState(sh);
  if (!state || !Array.isArray(state.students)) {
    return jsonResponse({ ok: false, error: 'Chưa có dữ liệu học viên trên hệ thống.' });
  }

  const matched = [];
  const matchedNames = {};
  state.students.forEach(function(s) {
    const sPhone = normalizePhone(s.phone);
    if (!sPhone || sPhone !== phone) return;
    const expectedPin = String(s.parentPin || '').trim() || sPhone.slice(-4);
    if (pin !== expectedPin) return;

    matchedNames[String(s.fullName || '').trim().toLowerCase()] = true;
    (s.members || []).forEach(function(m) {
      matchedNames[String(m || '').trim().toLowerCase()] = true;
    });
    (s.memberProfiles || []).forEach(function(mp) {
      matchedNames[String(mp.name || '').trim().toLowerCase()] = true;
    });

    matched.push({
      id: s.id || '',
      fullName: s.fullName || '',
      parentName: s.parentName || '',
      isGroup: !!s.isGroup,
      groupName: s.groupName || '',
      members: s.members || [],
      memberProfiles: (s.memberProfiles || []).map(function(mp) {
        return {
          name: mp.name || '',
          gender: mp.gender || 'female',
          birthDate: mp.birthDate || '',
          avatarData: mp.avatarData || '',
          progressNote: mp.progressNote || ''
        };
      }),
      gender: s.gender || 'female',
      birthDate: s.birthDate || '',
      avatarData: s.avatarData || '',
      isDropped: !!s.isDropped,
      scheduleDays: s.scheduleDays || [],
      scheduleSlot: s.scheduleSlot || '',
      level: s.level || '',
      recitalPiece: s.recitalPiece || '',
      lessonHistory: Array.isArray(s.lessonHistory) ? s.lessonHistory.slice(-50) : [],
      progressNote: s.progressNote || '',
      notes: s.notes || '',
      attendance: (s.attendance || []).slice(-30),
      courses: (s.courses || []).map(function(c) {
        return {
          id: c.id || '',
          courseName: c.courseName || '',
          tuitionFee: Number(c.tuitionFee || 0),
          discountPercent: Number(c.discountPercent || 0),
          isExempt: !!c.isExempt,
          startDate: c.startDate || '',
          endDate: c.endDate || '',
          reminderDaysBefore: Number(c.reminderDaysBefore || 5),
          status: c.status || 'active',
          isPaid: !!c.isPaid,
          preservedDays: Number(c.preservedDays || 0),
          pauseReason: c.pauseReason || ''
        };
      })
    });
  });

  if (!matched.length) {
    cache.put(rlKey, String(fails + 1), 600);
    return jsonResponse({
      ok: false,
      error: 'Không tìm thấy học viên khớp với SĐT và mã PIN này. Vui lòng kiểm tra lại hoặc liên hệ giáo viên.'
    });
  }

  cache.remove(rlKey);
  recordParentLogin(ss, matched, phone, params.device);

  const history = (state.paymentHistory || []).filter(function(tx) {
    const nm = String(tx.studentName || '').trim().toLowerCase();
    return !!matchedNames[nm];
  });

  const st = state.settings || {};
  const remoteUpdatedAt = String(sh.getRange('B1').getValue() || '');
  return jsonResponse({
    ok: true,
    updatedAt: remoteUpdatedAt,
    center: {
      centerName: st.centerName || 'Hùng Music Academy',
      centerSubtitle: st.centerSubtitle || 'Trung tâm Âm nhạc',
      bankId: st.bankCode || st.bankId || '',
      bankAccount: st.bankAccount || '',
      bankAccountName: st.bankOwner || st.bankAccountName || ''
    },
    students: matched,
    paymentHistory: history
  });
}

function doGet(e) {
  try {
    const params = (e && e.parameter) ? e.parameter : {};

    // API chỉ-đọc cho Cổng Phụ Huynh (không yêu cầu SECRET_KEY của giáo viên)
    if (params.action === 'parent_lookup') {
      return handleParentLookup(params);
    }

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
    if (params.action === 'parent_logs') {
      const summary = getParentLoginSummary(ss);
      return jsonResponse({ ok: true, parentLoginStats: summary.stats, parentLoginLogs: summary.logs });
    }

    if (!sh) return jsonResponse({ ok: true, syncVersion: 0, state: null });
    const state = readChunkedState(sh);
    if (!state) return jsonResponse({ ok: true, syncVersion: remoteVersion, state: null });
    state.syncVersion = remoteVersion;
    const loginSummary = getParentLoginSummary(ss);
    return jsonResponse({ ok: true, syncVersion: remoteVersion, updatedAt: remoteUpdatedAt, state: state, parentLoginStats: loginSummary.stats, parentLoginLogs: loginSummary.logs });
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

    if (!force && remoteVersion > 0 && baseVersion < remoteVersion) {
      return jsonResponse({
        ok: false,
        conflict: true,
        error: 'Dữ liệu trên Google đã có phiên bản mới hơn (v' + remoteVersion + '). Hãy tải bản mới nhất về trước để tránh ghi đè!',
        remoteVersion: remoteVersion
      });
    }

    const nextVersion = remoteVersion + 1;
    const nowIso = new Date().toISOString();
    state.syncVersion = nextVersion;
    state.updatedAt = nowIso;
    if (state.settings) delete state.settings.googleSyncKey;

    writeChunkedState(stateSh, state, nowIso, nextVersion);
    appendBackupSnapshot(ss, state, nowIso, nextVersion);

    // 1. Bảng DanhSachHocVien
    const viewSh = getOrCreateSheet(ss, VIEW_SHEET);
    viewSh.clearContents();
    const rows = [[
      'Họ và tên', 'Giới tính', 'Ngày sinh', 'Trạng thái', 'Nhóm gia đình', 'Số HV', 'Khóa học',
      'Bắt đầu', 'Kết thúc', 'Học phí thực (VNĐ)', 'Giảm (%)', 'Tình trạng HP',
      'Tên phụ huynh', 'Số điện thoại', 'Lịch học', 'Trình độ', 'Bài học hiện tại', 'Bài dự thi cuối năm', 'Ghi chú'
    ]];
    (state.students || []).forEach(function(s) {
      const hc = (s.members && s.members.length) ? s.members.length : 1;
      const sched = ((s.scheduleDays || []).join(', ') + ' ' + (s.scheduleSlot || '')).trim();
      const genderLabel = s.isGroup ? 'Nhóm' : (s.gender === 'male' ? 'Nam' : 'Nữ');
      const activeLabel = s.isDropped ? 'Đã nghỉ học' : 'Đang học';
      (s.courses || []).forEach(function(c) {
        const fee = c.isExempt ? 0 : Math.round((Number(c.tuitionFee) || 0) * (100 - (Number(c.discountPercent) || 0)) / 100);
        rows.push([
          s.fullName || '',
          genderLabel,
          s.birthDate ? fmtVN(s.birthDate) : '',
          activeLabel,
          s.isGroup ? (s.groupName || 'Nhóm') : 'Cá nhân',
          hc,
          c.courseName || '',
          fmtVN(c.startDate),
          fmtVN(c.endDate),
          fee,
          c.isExempt ? 100 : (Number(c.discountPercent) || 0),
          c.isExempt ? 'Miễn học phí' : (c.isPaid ? 'Đã nộp' : 'Chưa nộp'),
          s.parentName || '',
          s.phone || '',
          sched,
          s.level || '',
          s.progressNote || '',
          s.recitalPiece || '',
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
