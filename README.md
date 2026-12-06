# Hùng Music – Ứng dụng Android Quản lý Học viên Lớp Nhạc

Ứng dụng Flutter Android giúp quản lý học viên lớp nhạc, học phí, lịch nhắc đóng học phí tự động và chế độ bảo lưu – tính ngày còn lại khi học lại.

## Tính năng chính
- **Tùy chỉnh tên trung tâm**: Mặc định **Hùng Music**, có thể đổi tên và mô tả ngay trong ứng dụng để trung tâm khác sử dụng.
- **Quản lý học viên**: Thêm, sửa, xóa học viên với họ tên, khóa học, học phí (VNĐ), ngày bắt đầu/hết hạn, số điện thoại và ghi chú.
- **Lịch nhắc học phí tự động**: Tự động đặt thông báo Android trước hạn đóng học phí (mặc định 5 ngày, tùy chỉnh từng học viên).
- **Bảo lưu & Học lại**: Khi học viên nghỉ dài hạn, hệ thống tính và lưu số ngày còn lại. Khi bấm **Học lại**, hệ thống tự động cộng đúng số ngày đã bảo lưu vào ngày quay lại để tính hạn đóng học phí mới.

## Cách build file APK tự động bằng GitHub Actions
1. Tạo repository mới trên GitHub và tải toàn bộ thư mục này lên nhánh `main`.
2. Mở tab **Actions** → chọn workflow **Build Android APK** (tự động chạy khi push).
3. Khi build xong, tải file `hung-music-manager-apk` (`app-release.apk`) về điện thoại Android để cài đặt.
