# Bài làm DevOps – ShopLite

Họ tên: Đỗ Đức Mạnh
Mã sinh viên: PTIT-HN-214
Lớp: KS24-CNTT2
Repository: https://github.com/domanh09012006/KS24-CNTT2_DevOps_DanhGiaNangLuc

## Pha 1 (không dùng AI) – tự đánh dấu phần đã push trước mốc 1

- [x] 4.1.1 Git  - [x] 4.1.2 Nginx  - [x] 4.1.3 PostgreSQL
- [ ] 4.2.1 Dockerfile  - [ ] 4.2.2 docker-compose  - [ ] 4.2.3 CI

## Pha 2 (được dùng AI)

### Báo cáo sự cố hệ thống junior/

- **Sự cố 1 — Dịch vụ `web` khai báo phụ thuộc sai tên dịch vụ (`api`)**
  - **Hiện tượng:** Chạy `docker compose -f junior/docker-compose.yml up -d --build` báo lỗi ngay khi phân tích cấu hình: `service "web" depends on undefined service "api"`.
  - **Nguyên nhân:** Dịch vụ backend trong `junior/docker-compose.yml` tên là `shop`, nhưng mục `depends_on` của `web` lại ghi `api`.
  - **Cách sửa:** Đổi `depends_on` của `web` sang `shop` với `condition: service_healthy`.
  - **Kiểm chứng:** `docker compose -f junior/docker-compose.yml config` và `docker compose -f junior/docker-compose.yml ps`.

- **Sự cố 2 — Mount thư mục `./nginx` đè vào đường dẫn tệp cấu hình Nginx**
  - **Hiện tượng:** Container `web` lỗi khi khởi tạo/mount volume (xem ở output `docker compose up` hoặc `docker inspect`), không thể gắn thư mục host lên tệp `/etc/nginx/conf.d/default.conf` trong container.
  - **Nguyên nhân:** Trong `junior/docker-compose.yml`, dịch vụ `web` cấu hình `./nginx:/etc/nginx/conf.d/default.conf:ro` (gắn thư mục vào đường dẫn của một tệp).
  - **Cách sửa:** Sửa volume của `web` thành `./nginx/default.conf:/etc/nginx/conf.d/default.conf:ro`.
  - **Kiểm chứng:** `docker compose -f junior/docker-compose.yml up -d --build` và `docker compose -f junior/docker-compose.yml logs web`.

- **Sự cố 3 — Lệch tên CSDL giữa `db` và `shop`**
  - **Hiện tượng:** Dịch vụ `shop` không kết nối được PostgreSQL; xem log bằng `docker compose -f junior/docker-compose.yml logs shop` thấy lỗi `FATAL: database "shoplite" does not exist`.
  - **Nguyên nhân:** Dịch vụ `db` khởi tạo `POSTGRES_DB: shop`, trong khi `shop` kết nối tới `DB_NAME: shoplite`.
  - **Cách sửa:** Đổi `POSTGRES_DB` của `db` thành `shoplite` cho khớp với `DB_NAME` của `shop` (và khai báo rõ `DB_PORT: "5432"`).
  - **Kiểm chứng:** `docker compose -f junior/docker-compose.yml logs shop` và `curl http://localhost:8085/actuator/health` trả `"db":{"status":"UP"}`.

- **Sự cố 4 — Nginx `proxy_pass` sai cổng của `shop` (`8080` thay vì `9090`)**
  - **Hiện tượng:** Gọi qua proxy `curl http://localhost:8085/api/products` trả `502 Bad Gateway`; xem `docker compose -f junior/docker-compose.yml logs web` có lỗi `Connection refused` tới `shop:8080`.
  - **Nguyên nhân:** `shop` chạy ở cổng `9090` (`SERVER_PORT: "9090"`), nhưng `junior/nginx/default.conf` vẫn cấu hình `proxy_pass http://shop:8080;`.
  - **Cách sửa:** Đổi thành `proxy_pass http://shop:9090;` trong `junior/nginx/default.conf`.
  - **Kiểm chứng:** `curl -i http://localhost:8085/api/products` trả `200 OK` và `curl -i http://localhost:8085/actuator/health` trả `UP`.

- **Sự cố 5 — Thiếu `healthcheck`, `shop` chưa chờ `db` sẵn sàng, cấu hình `.gitignore` / `.env` và yêu cầu vận hành nâng cao**
  - **Hiện tượng:** Khi chạy lần đầu trên volume trống, `shop` khởi động trước khi PostgreSQL nhận kết nối nên gặp lỗi kết nối; `docker compose ps` chưa có trạng thái `healthy`; `.gitignore` còn dòng `!junior/.env` có nguy cơ làm commit tệp `junior/.env`, và `junior/.env.example` bị ghi nhầm khóa của compose gốc.
  - **Nguyên nhân:** Thiếu `healthcheck` trên `db` và `shop`; `depends_on` mới ở mức mặc định nên không chờ `db` sẵn sàng thật sự; thiếu chính sách `restart` và giới hạn bộ nhớ cho `shop`; `.gitignore` bỏ qua ngoại lệ sai cho `junior/.env`.
  - **Cách sửa:** Thêm `healthcheck` dùng `pg_isready` cho `db` và `wget http://localhost:9090/actuator/health` cho `shop`; đặt `depends_on` với `condition: service_healthy` cho `shop` (chờ `db`) và `web` (chờ `shop`); thêm `restart: unless-stopped` cho cả 3 dịch vụ; giới hạn `mem_limit: 512m` cho `shop`; chỉ mở cổng `8085:80` ở `web`; khôi phục `junior/.env.example` (`DB_PASSWORD=doi_mat_khau_nay`) và xóa `!junior/.env`, `!junior/.env.*` khỏi `.gitignore`.
  - **Kiểm chứng:** Chạy `docker compose -f junior/docker-compose.yml down -v && docker compose -f junior/docker-compose.yml up -d --build`, kiểm tra `docker compose -f junior/docker-compose.yml ps` (`db` và `shop` đều `healthy`), `docker inspect` xác nhận `RestartCount=0`, `Memory=536870912`, chỉ `web` mở cổng `8085`, và `git check-ignore -v junior/.env`.

### Pipeline phát hành (release.yml): lỗi đã sửa

- **Lỗi 1 — Sai trigger workflow (`on`)**
  - **Hiện tượng:** Khi đẩy tag `phat-hanh-*`, workflow `Phat hanh image` không tự chạy trên GitHub Actions.
  - **Nguyên nhân:** Cấu hình cũ dùng `on: release: types: [published]` thay vì kích hoạt theo tag push.
  - **Cách sửa:** Đổi sang `on: push: tags: ['phat-hanh-*']`.
  - **Kiểm chứng:** Kiểm tra cấu hình trigger trong `.github/workflows/release.yml` và khi chạy `git push origin phat-hanh-1`.

- **Lỗi 2 — Thiếu quyền ghi package lên GHCR (`permissions`)**
  - **Hiện tượng:** Bước đẩy image lên `ghcr.io` thất bại với lỗi từ chối quyền (`permission_denied: write_package` trong log GitHub Actions).
  - **Nguyên nhân:** `permissions` chỉ có `contents: read`, thiếu `packages: write`.
  - **Cách sửa:** Bổ sung `packages: write` vào `permissions`.
  - **Kiểm chứng:** Kiểm tra phần `permissions` trong `.github/workflows/release.yml` và kết quả job `publish` trên GitHub Actions.

- **Lỗi 3 — `setup-java` thiếu `distribution` và bước test gọi sai `gradlew`**
  - **Hiện tượng:** Job lỗi ở bước cài Java (`Input required and not supplied: distribution`) hoặc ở bước test trên Linux (`gradlew: command not found`, có nguy cơ lỗi CRLF / thiếu quyền `+x`).
  - **Nguyên nhân:** `actions/setup-java@v4` thiếu `distribution: temurin`; runner Ubuntu cần gọi `./gradlew` đã xử lý CRLF và cấp quyền thực thi.
  - **Cách sửa:** Thêm `distribution: temurin` và `cache: gradle`; thêm bước `sed -i 's/\r$//' gradlew && chmod +x gradlew` và chạy `./gradlew test --no-daemon`.
  - **Kiểm chứng:** Chạy kiểm chứng `gradle test --no-daemon` trong container `gradle:8.10.2-jdk17-alpine` cho kết quả `BUILD SUCCESSFUL`.

- **Lỗi 4 — Chưa bật `push: true`, tên owner không ép chữ thường, chưa tách điều kiện test xanh, thiếu tag `latest` và thiếu `APP_VERSION`**
  - **Hiện tượng:** Image không được đẩy lên registry (`push: false`); tên owner viết hoa gây lỗi định dạng tên image OCI; chưa tách job phụ thuộc test xanh; thiếu tag `latest`; container phát hành chạy độc lập trả `/api/version` là `dev` thay vì tên tag.
  - **Nguyên nhân:** `build-push-action` đặt `push: false`, dùng trực tiếp `${{ github.repository_owner }}`, chỉ gắn 1 tag, chưa có `needs: test`, chưa truyền `build-args: APP_VERSION=${{ github.ref_name }}` và `app/Dockerfile` chưa khai báo `ARG`/`ENV APP_VERSION`.
  - **Cách sửa:** Tách hai job `test` và `publish` (`needs: test`); chuyển `github.repository_owner` sang chữ thường bằng `tr '[:upper:]' '[:lower:]'`; bật `push: true` (`provenance: false`); gắn đồng thời hai tag `:<tag>` và `:latest`; bổ sung `ARG APP_VERSION=dev` và `ENV APP_VERSION=${APP_VERSION}` vào `app/Dockerfile` rồi truyền `APP_VERSION=${{ github.ref_name }}` qua `build-args`.
  - **Kiểm chứng:** Kiểm chứng cục bộ bằng `docker build --build-arg APP_VERSION=phat-hanh-1 -t shoplite:phat-hanh-1 app` và chạy container với `SPRING_PROFILES_ACTIVE=local` gọi `GET /api/version` trả đúng `{"version":"phat-hanh-1"}`.

### Nhật ký dùng AI

- **Bước 1 — Hoàn thiện `docker-compose.yml` và `.env.example` ở thư mục gốc (Mục 4.2.2)**
  - **Hỏi AI:** Cách ánh xạ 5 khóa `.env` sang biến môi trường của `database` và `shop`, cấu hình named volume, custom network và `restart: on-failure`.
  - **AI gợi ý:** Tạo `.env.example` với 5 khóa yêu cầu; ánh xạ vào `docker-compose.yml`, tách `db-data` và `shoplite-net` ở cấp gốc, thêm `healthcheck` cho `database` và `depends_on: condition: service_healthy`.
  - **Giữ / sửa / bỏ và lý do:** Giữ toàn bộ thiết kế và chỉnh `pg_isready` dùng `$$POSTGRES_USER` / `$$POSTGRES_DB` để Docker Compose không nội suy nhầm biến môi trường phía host. Đã kiểm chứng thực tế bằng `docker compose up -d --build`, `/actuator/health` (`db` UP), `/api/version` (`1.0.0`), `POST /api/products` (201) và `down`/`up -d` giữ nguyên dữ liệu.

- **Bước 2 — Thiết lập pipeline CI (`.github/workflows/ci.yml`, Mục 4.2.3)**
  - **Hỏi AI:** Cấu hình workflow GitHub Actions cho dự án Gradle nằm trong thư mục con `app/`, cache Gradle, xử lý `gradlew` và upload artifact `app-jar`.
  - **AI gợi ý:** Dùng `actions/checkout@v4`, `actions/setup-java@v4` (`distribution: temurin`, `java-version: '17'`, `cache: gradle`), `defaults.run.working-directory: app`, xử lý CRLF + `chmod +x` cho `gradlew`, chạy test, `bootJar` và `actions/upload-artifact@v4`.
  - **Giữ / sửa / bỏ và lý do:** Giữ cấu trúc gọn sạch, bổ sung `if-no-files-found: error` ở bước upload artifact để phát hiện ngay nếu file `app/build/libs/shoplite.jar` không được tạo ra.

- **Bước 3 — Chẩn đoán và sửa `junior/`, `app/Dockerfile` và `.gitignore` (Mục 4.3.1, 4.3.4 a–b)**
  - **Hỏi AI:** Chẩn đoán toàn bộ lỗi trong `junior/docker-compose.yml`, `junior/nginx/default.conf`, `junior/.env.example`, kiểm tra `.gitignore` và tối ưu `app/Dockerfile`.
  - **AI gợi ý:** Phát hiện 5 nhóm lỗi ở `junior/` (tên dịch vụ `api`, mount thư mục đè file Nginx, lệch `POSTGRES_DB`, sai cổng `proxy_pass` 8080, thiếu `healthcheck`/`service_healthy`/`restart`/`mem_limit`), phát hiện `!junior/.env` trong `.gitignore` và `junior/.env.example` bị ghi nhầm khóa của root; gợi ý tối ưu `app/Dockerfile` bỏ lớp `chown` trùng lặp.
  - **Giữ / sửa / bỏ và lý do:**
    - Giữ toàn bộ bản sửa cho `junior/` và xóa `!junior/.env`, `!junior/.env.*` khỏi `.gitignore` để không lộ file môi trường thật khi commit.
    - Điều chỉnh `app/Dockerfile` sang base build `gradle:8.10.2-jdk17-alpine` (dùng lệnh `gradle` sẵn có) vì `gradle:8.5-jdk17-alpine` chạy `./gradlew` bị treo khi tải `gradle-8.10.2-bin.zip` trong môi trường Docker cục bộ, dùng `COPY --chown=appuser:appgroup` để giảm ~52.8 MB layer trùng lặp, và sửa `HEALTHCHECK` dùng `${SERVER_PORT:-8080}` để tương thích cổng 9090 của `junior/`.
    - Kiểm chứng đầy đủ với `docker compose -f junior/docker-compose.yml up -d --build`: `db` và `shop` đều `healthy`, `RestartCount=0`, `Memory=536870912`, chỉ `web` mở cổng `8085`, `GET /api/products` trả 200 và `GET /actuator/health` trả `UP` (`db` UP).

- **Bước 4 — Sửa pipeline phát hành (`.github/workflows/release.yml`, Mục 4.3.2, 4.3.4 c–d)**
  - **Hỏi AI:** Tìm tất cả lỗi khiến `release.yml` không chạy khi đẩy tag `phat-hanh-*`, không đẩy được lên GHCR và không gắn đúng phiên bản tag vào `/api/version`.
  - **AI gợi ý:** Đổi trigger sang `push.tags`, thêm `packages: write`, sửa `setup-java` và `./gradlew`, chuyển `github.repository_owner` sang chữ thường, bật `push: true`, tách job `test` và `publish`, gắn tag `<tag>` + `latest`, và truyền `APP_VERSION` qua `build-args` kết hợp `ARG`/`ENV` trong `app/Dockerfile`.
  - **Giữ / sửa / bỏ và lý do:** Giữ phương án tách hai job `test` -> `publish` (`needs: test`) để đảm bảo chỉ build/push khi test xanh và thêm `provenance: false` để manifest trên GHCR gọn sạch. Đã kiểm chứng cơ chế `APP_VERSION` cục bộ với `--build-arg APP_VERSION=phat-hanh-1` và kiểm tra unit test `gradle test --no-daemon` thành công.
