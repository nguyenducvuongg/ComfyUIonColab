# Feature Specification: ComfyColab macOS Native Desktop Application (v2)

**Feature Branch**: `001-comfycolab-macos-v2`

**Created**: 2026-12-06

**Status**: Draft

**Input**: User description: "Xây dựng đặc tả hợp nhất cho ứng dụng desktop macOS ComfyColab v2 kết nối GPU đám mây Google Colab và đồng bộ Google Drive thống nhất với hệ sinh thái ComfyUI_Data hiện có."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Khởi chạy GPU & Mở ComfyUI Không Cần Terminal (Priority: P1)

Là người dùng máy Mac sở hữu gói tài khoản Google Colab trả phí (Pro, Pro+ hoặc Pay-as-you-go), tôi muốn mở ứng dụng ComfyColab trên macOS, chọn cấu hình GPU mong muốn, hoàn tất các bước cấp quyền tài khoản và Google Drive ngay qua hộp thoại trực quan, và vào thẳng giao diện ComfyUI mà không cần mở cửa sổ dòng lệnh hay tự thiết lập notebook. Toàn bộ mô hình AI, custom nodes, ảnh đầu vào/đầu ra và workflow trước đây của tôi trong kho Google Drive hiện có phải được giữ nguyên và nhận diện tự động.

**Why this priority**: Đây là giá trị cốt lõi tạo nên MVP hoạt động được: thay thế hoàn toàn việc mở tab trình duyệt Colab, chạy cell thủ công và gõ lệnh kết nối, đồng thời đảm bảo người dùng hiện tại không bị mất hay tách đôi dữ liệu sẵn có trên Google Drive.

**Independent Test**: Có thể kiểm chứng độc lập bằng cách khởi chạy ứng dụng trên máy Mac sạch công cụ, hoàn tất bước kiểm tra/cài đặt môi trường 1-click, chọn GPU T4, hoàn tất xác thực tài khoản Colab và cấp quyền Google Drive, và xác nhận trình duyệt mặc định tự động mở giao diện ComfyUI hiển thị đúng toàn bộ model, custom nodes và workflow từ thư mục `MyDrive/ComfyUI_Data` sẵn có.

**Acceptance Scenarios**:

1. **Given** người dùng mở ứng dụng lần đầu trên máy Mac chưa cài công cụ điều phối Colab hoặc chưa có khóa bảo mật truy cập từ xa, **When** người dùng kiểm tra môi trường hoặc nhấn khởi chạy, **Then** ứng dụng tự động phát hiện thành phần còn thiếu, cho phép cài đặt/tạo khóa tự động chỉ bằng 1 thao tác mà không yêu cầu mở cửa sổ dòng lệnh.
2. **Given** phiên tài khoản Colab chưa từng đăng nhập trước đó trên máy Mac, **When** hệ thống yêu cầu xác thực tài khoản Colab hoặc xác thực quyền truy cập Google Drive, **Then** ứng dụng tự động mở trình duyệt tối đa một lần cho mỗi bước, hiển thị hộp thoại hướng dẫn tương ứng (nhập mã xác thực hoặc nhấn xác nhận hoàn tất trong giới hạn thời gian) và tiếp tục quy trình sau khi người dùng xác nhận.
3. **Given** Google Drive của người dùng đã chứa kho dữ liệu `MyDrive/ComfyUI_Data` (gồm các thư mục model, `output/`, `input/`, `user/default/workflows/` và gói sao lưu custom nodes), **When** máy chủ GPU khởi động xong, **Then** ComfyUI nhận diện đầy đủ mọi mô hình, workflow, custom nodes và thư mục xuất kết quả trong kho `MyDrive/ComfyUI_Data` mà không tạo kho dữ liệu mới tách rời.
4. **Given** máy chủ ComfyUI đã sẵn sàng nhận yêu cầu trên máy Mac, **When** quy trình khởi tạo hoàn tất, **Then** trình duyệt mặc định tự động mở địa chỉ làm việc cục bộ của ComfyUI và thanh tiến trình chuyển sang trạng thái sẵn sàng.

---

### User Story 2 - An Toàn Compute Units, Tự Phục Hồi & Nối Lại Phiên (Priority: P1)

Là người dùng chạy các tác vụ tạo ảnh và video dài trên GPU trả phí, tôi muốn theo dõi mức dùng VRAM và thời gian chạy ngay trên thanh menu macOS, được bảo vệ khỏi việc quên tắt GPU (qua cơ chế tự dừng khi rảnh và cảnh báo khi tắt ứng dụng hoặc gập máy), và không bị gián đoạn tác vụ đang render nếu kết nối mạng cục bộ chập chờn hoặc khi tôi mở lại ứng dụng sau khi đóng nhầm.

**Why this priority**: Rủi ro lớn nhất của người dùng GPU trả phí là lãng phí hạn mức Compute Units khi để GPU rảnh hoặc rớt giữa chừng khi đang render video. Tính năng này bảo vệ chi phí và độ tin cậy ngang hàng với việc khởi chạy.

**Independent Test**: Có thể kiểm chứng độc lập bằng cách: (a) ngắt rồi bật lại Wi-Fi trong lúc ComfyUI đang xử lý tác vụ để xác minh đường truyền tự nối lại mà tác vụ trên GPU vẫn chạy tiếp và hoàn tất; (b) để hàng đợi rảnh vượt ngưỡng cấu hình để kiểm tra thông báo cảnh báo trước khi tự dừng GPU; (c) đóng và mở lại ứng dụng để kiểm tra khả năng nối lại phiên đang hoạt động; (d) thử thoát ứng dụng khi phiên đang chạy để kiểm tra hộp thoại xác nhận dừng GPU.

**Acceptance Scenarios**:

1. **Given** phiên GPU đang chạy ComfyUI, **When** ứng dụng kiểm tra trạng thái định kỳ, **Then** thanh menu macOS hiển thị tên GPU, dung lượng VRAM đang dùng/tổng dung lượng, thời gian chạy, trạng thái hàng đợi và nút **Dừng GPU** khẩn cấp.
2. **Given** Wi-Fi tạm mất hoặc máy Mac vừa thức dậy sau chế độ ngủ trong lúc GPU đang render, **When** kết nối mạng phục hồi, **Then** ứng dụng tự động thiết lập lại cầu nối truyền tải mà không làm gián đoạn hoặc tắt tiến trình ComfyUI đang chạy trên máy chủ từ xa.
3. **Given** hàng đợi xử lý của ComfyUI không có tác vụ đang chạy hoặc chờ liên tục trong khoảng thời gian cấu hình (mặc định 20 phút) và đường truyền đang ổn định, **When** thời gian rảnh đạt ngưỡng cảnh báo (2 phút trước hạn) rồi đạt ngưỡng tự dừng, **Then** ứng dụng gửi thông báo macOS cảnh báo trước và tự động dừng hẳn máy chủ GPU nếu vẫn không có tác vụ mới.
4. **Given** người dùng thoát ứng dụng hoặc máy Mac chuẩn bị vào chế độ ngủ trong khi phiên GPU vẫn đang hoạt động, **When** sự kiện thoát hoặc ngủ được kích hoạt, **Then** ứng dụng chặn thoát đột ngột và hiển thị lựa chọn dừng GPU trước khi thoát hoặc giữ nguyên phiên từ xa.
5. **Given** có một phiên máy chủ đang chạy sẵn trên tài khoản Colab từ lần sử dụng trước, **When** người dùng mở ứng dụng, **Then** ứng dụng tự động phát hiện phiên đang hoạt động và cho phép nối lại thay vì tạo thêm máy chủ GPU mới gây tốn chi phí kép.

---

### User Story 3 - Không Gian Làm Việc ComfyUI Tích Hợp Trên Desktop (Priority: P2)

Là người dùng ưa thích trải nghiệm phần mềm desktop thống nhất, tôi muốn sử dụng giao diện ComfyUI trực tiếp bên trong cửa sổ ứng dụng macOS (tải ảnh/video lên để xử lý, kéo-thả workflow, lưu và đổi tên workflow, tải kết quả về máy, dùng phím tắt sao chép/dán/hoàn tác quen thuộc), đồng thời vẫn có nút chuyển sang trình duyệt ngoài bất kỳ lúc nào nếu cần hiệu năng đồ họa cao nhất.

**Why this priority**: Chế độ mở bằng trình duyệt ngoài ở P1 đã đáp ứng đầy đủ công việc thực tế ngay lập tức; cửa sổ nhúng hoàn chỉnh (hỗ trợ đầy đủ hộp thoại chọn tệp, hộp thoại xác nhận/nhập tên và tải kết quả) nâng trải nghiệm lên mức phần mềm native thực thụ mà không chặn tiến độ ra mắt MVP.

**Independent Test**: Có thể kiểm chứng độc lập bên trong cửa sổ ứng dụng bằng cách: bấm chọn tệp trên node nạp ảnh/video để mở hộp thoại chọn tệp macOS, lưu/đổi tên workflow qua hộp thoại nhập tên, kéo-thả tệp workflow vào khung làm việc, tải ảnh kết quả về thư mục Tải về trên máy Mac, dùng phím tắt bàn phím, và bấm nút mở sang trình duyệt ngoài.

**Acceptance Scenarios**:

1. **Given** người dùng chọn chế độ hiển thị tích hợp trong ứng dụng, **When** người dùng bấm nút tải ảnh/video lên ở các node đầu vào hoặc mở tệp workflow từ máy Mac, **Then** hộp thoại chọn tệp của macOS mở ra và tệp được nạp vào ComfyUI thành công.
2. **Given** người dùng thao tác lưu, đổi tên hoặc xóa workflow trong giao diện tích hợp, **When** giao diện web yêu cầu xác nhận hoặc nhập tên, **Then** ứng dụng hiển thị hộp thoại nhập văn bản/xác nhận gốc của macOS và lưu đúng kết quả vào kho lưu trữ trên Google Drive.
3. **Given** người dùng tải ảnh, video hoặc tệp workflow JSON từ giao diện tích hợp về máy Mac, **When** thao tác tải xuống được kích hoạt (bao gồm tệp tạo động trên trình duyệt), **Then** tệp được lưu an toàn vào thư mục Downloads của người dùng và tự động đổi tên nếu trùng.
4. **Given** người dùng kéo-thả tệp workflow hoặc ảnh chứa metadata workflow từ Finder vào cửa sổ làm việc hoặc nhấn phím tắt sao chép/dán/hoàn tác, **When** thao tác diễn ra, **Then** workflow được nạp chính xác và các phím tắt hoạt động bình thường.
5. **Given** người dùng đang xem giao diện tích hợp, **When** người dùng bấm nút "Mở trên trình duyệt ngoài", **Then** ứng dụng mở ngay đúng đường dẫn phiên hiện tại trong trình duyệt mặc định.

---

### User Story 4 - Tải Mô Hình AI Nhanh Vào Google Drive Từ Ứng Dụng (Priority: P3)

Là người dùng cần bổ sung checkpoint, LoRA, VAE hoặc model video mới, tôi muốn dán đường dẫn tải đơn lẻ hoặc danh sách nhiều đường dẫn kèm khóa API trực tiếp ngay trong ứng dụng macOS để máy chủ GPU tải tốc độ cao thẳng vào đúng danh mục trên Google Drive mà không cần mở notebook tải model riêng.

**Why this priority**: Đây là tiện ích gia tăng giúp hợp nhất toàn bộ quy trình tải model hiện có vào một ứng dụng duy nhất sau khi luồng khởi chạy, bảo vệ Compute Units và không gian làm việc đã hoàn chỉnh.

**Independent Test**: Có thể kiểm chứng độc lập bằng cách mở cửa sổ tải model trong lúc phiên GPU đang hoạt động, dán một URL model kèm chọn danh mục (ví dụ `loras`), theo dõi tiến độ tải và xác nhận tệp xuất hiện trong `MyDrive/ComfyUI_Data/models/loras/` mà không làm lộ token trong nhật ký hiển thị.

**Acceptance Scenarios**:

1. **Given** phiên GPU đang kết nối và người dùng mở bảng Tải Mô Hình, **When** người dùng nhập URL model (đơn lẻ hoặc danh sách nhiều dòng theo nhóm danh mục) và nhấn bắt đầu tải, **Then** tiến trình tải tốc độ cao được thực thi trực tiếp vào thư mục danh mục tương ứng trong `MyDrive/ComfyUI_Data/models/` và cho phép bỏ qua tệp đã tồn tại.
2. **Given** URL chứa khóa API hoặc token truy cập nhạy cảm, **When** nhật ký tải được hiển thị trên giao diện người dùng, **Then** token nhạy cảm luôn được che giấu hoàn toàn trong mọi dòng nhật ký.

---

### Edge Cases

- **Thiếu công cụ phụ thuộc trên máy Mac**: Khi máy chưa cài đặt công cụ kết nối Colab hoặc chưa có khóa xác thực SSH chuẩn hiện đại, ứng dụng phải chặn chuyển sang bước cấp phát GPU, hiển thị rõ thành phần thiếu và cung cấp nút khắc phục tự động 1-click.
- **Tài khoản miễn phí hoặc không đủ quyền cấp phát GPU**: Khi tài khoản người dùng đang dùng gói miễn phí bị từ chối kết nối điều khiển từ xa hoặc khi Google Colab hết tài nguyên GPU cao cấp (A100/H100), ứng dụng phải hiển thị thông báo phân biệt rõ lỗi giới hạn tài khoản/hết dung lượng GPU và gợi ý chuyển sang T4/L4 hoặc nâng cấp gói trả phí.
- **Xác thực Google Drive quá thời hạn 120 giây**: Nếu người dùng không hoàn tất bước cấp quyền Google Drive trong thời gian giới hạn của hệ thống, ứng dụng phải báo lỗi quá hạn rõ ràng, dọn dẹp phiên đang chờ và cho phép thử lại sạch sẽ thay vì treo vô hạn.
- **Đụng độ giới hạn một kết nối từ xa đồng thời**: Nếu phiên đang chuyển sang trạng thái nối lại sau khi rớt mạng hoặc có tiến trình cũ chưa đóng hẳn, ứng dụng phải chờ tiến trình cũ kết thúc hoàn toàn trước khi mở kết nối mới để tránh lỗi từ chối đồng thời, đồng thời tạm dừng bộ đếm thời gian rảnh trong lúc đang nối lại để không tắt nhầm phiên hợp lệ.
- **Cổng mạng cục bộ mặc định đang bị chiếm**: Nếu cổng 8188 trên máy Mac đang được một ứng dụng khác sử dụng, ứng dụng tự động tìm cổng khả dụng kế tiếp (trong dải 8188–8199) hoặc thông báo rõ cho người dùng thay vì khởi tạo thành công giả rồi nối nhầm sang dịch vụ khác.
- **Thao tác trên dữ liệu cũ trên Google Drive**: Nếu trên Drive chưa có thư mục `ComfyUI_Data`, hệ thống tự động tạo đầy đủ cấu trúc chuẩn; nếu đã có dữ liệu và gói sao lưu custom nodes từ trước, hệ thống khôi phục và đồng bộ bổ sung mà không ghi đè mất workflow hay model hiện hữu.
- **Phân phối ứng dụng không Sandbox trên macOS**: Vì ứng dụng cần gọi công cụ hệ thống và đọc cấu hình kết nối trên máy cá nhân, quy trình cài đặt/mở ứng dụng phải có hướng dẫn rõ ràng về cấp quyền mở ứng dụng đáng tin cậy cho người dùng cá nhân và quy trình ký số cho bản phát hành công khai.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Hệ thống MUST kiểm tra tự động môi trường máy cục bộ trước mỗi phiên (sự hiện diện của công cụ điều phối Colab tại các thư mục cài đặt chuẩn, cặp khóa xác thực Ed25519 hợp lệ, và cấu hình tắt kiểm tra cập nhật tự động của công cụ điều phối nhằm tránh làm hỏng luồng dữ liệu nền), đồng thời cung cấp thao tác 1-click để cài đặt công cụ hoặc sinh khóa còn thiếu.
- **FR-002**: Hệ thống MUST hỗ trợ hai bước xác thực tương tác riêng biệt trong luồng khởi tạo: (a) xác thực tài khoản Colab lần đầu bằng mã xác nhận hiển thị từ trình duyệt, và (b) xác thực gắn kết Google Drive bằng xác nhận tiếp tục hoặc mã từ trình duyệt trong giới hạn thời gian 120 giây, không tự ý mở trùng lặp tab trình duyệt khi công cụ nền đã tự mở.
- **FR-003**: Hệ thống MUST cho phép người dùng chọn loại GPU (T4, L4, G4, A100, H100) và tùy chọn bộ nhớ cao (High-RAM), cấp phát phiên từ xa theo tên phiên nhất quán (`comfy-app`), và phân loại rõ lỗi hết tài nguyên GPU hoặc giới hạn gói tài khoản.
- **FR-004**: Hệ thống MUST duy trì tối đa một đường truyền điều khiển từ xa hoạt động tại mỗi thời điểm cho mỗi phiên máy chủ để tránh lỗi từ chối kết nối đồng thời, tự động chọn cổng cục bộ trống bắt đầu từ `8188` và từ chối nối nhầm nếu cổng đã bị chiếm.
- **FR-005**: Quy trình chuẩn bị trên máy chủ GPU MUST tái sử dụng toàn bộ kho lưu trữ chung `MyDrive/ComfyUI_Data/` (bao gồm toàn bộ 37 danh mục model, thư mục `input/` và `output/` cấu trúc phẳng, `user/default/workflows/`, cấu hình token và sao lưu custom nodes), nhận diện trạng thái Google Drive đã được gắn sẵn mà không yêu cầu chạy trong môi trường notebook tương tác.
- **FR-006**: Quy trình chuẩn bị trên máy chủ GPU MUST tái sử dụng đầy đủ các cơ chế tối ưu hiện có của dự án (tối ưu bộ nhớ cấp phát và CUDA, khôi phục/sao lưu custom nodes nén tốc độ cao, vá tương thích quản lý người dùng và đa phương tiện, đồng bộ tức thì một chiều từ thư mục kết quả sang đầu vào).
- **FR-007**: Tiến trình máy chủ ComfyUI trên máy chủ GPU MUST chạy tách biệt khỏi vòng đời phiên điều khiển từ xa để việc mất mạng tạm thời hoặc đưa máy Mac vào chế độ ngủ không làm tắt ComfyUI giữa chừng.
- **FR-008**: Hệ thống MUST tự động phát hiện mất kết nối đường truyền và thực hiện nối lại sạch sẽ (chỉ sau khi kết nối cũ đã đóng hoàn toàn), giữ nguyên toàn bộ trạng thái công việc đang chạy trên GPU.
- **FR-009**: Khi ứng dụng khởi chạy, hệ thống MUST kiểm tra danh sách phiên đang tồn tại trên tài khoản Colab; nếu phiên `comfy-app` đang chạy, cho phép nối lại phiên cũ ngay thay vì tạo máy chủ GPU mới.
- **FR-010**: Hệ thống MUST theo dõi thông số GPU, VRAM, RAM và trạng thái hàng đợi định kỳ mỗi 5 giây hoàn toàn thông qua kênh cục bộ đã thiết lập mà không mở thêm kết nối điều khiển từ xa thứ hai.
- **FR-011**: Hệ thống MUST tích hợp bộ đếm thời gian rảnh tự động dừng GPU (mặc định 20 phút, cho phép cấu hình): đặt lại bộ đếm khi hàng đợi có tác vụ đang chạy hoặc đang chờ, tạm dừng bộ đếm trong thời gian đang mất kết nối/chờ nối lại, gửi thông báo macOS cảnh báo trước khi tự dừng 2 phút, và tự động tắt máy chủ GPU khi đạt ngưỡng.
- **FR-012**: Hệ thống MUST hiển thị trạng thái phiên, GPU, VRAM, thời gian chạy và nút **Dừng GPU** nhanh trên thanh menu macOS, đồng thời chặn thao tác thoát ứng dụng đột ngột hoặc cảnh báo trước khi máy vào chế độ ngủ nếu phiên GPU chưa dừng.
- **FR-013**: Khi máy chủ ComfyUI sẵn sàng, ứng dụng MUST hỗ trợ mở giao diện bằng trình duyệt mặc định (mặc định cho phiên bản nền tảng) và tùy chọn mở trong cửa sổ làm việc tích hợp ngay trong ứng dụng.
- **FR-014**: Chế độ cửa sổ làm việc tích hợp MUST hỗ trợ đầy đủ hộp thoại chọn tệp tải lên, hộp thoại cảnh báo/xác nhận/nhập văn bản cho thao tác workflow, tải xuống tệp đầu ra (kể cả liên kết tạo động trên trình duyệt) với xử lý chống trùng tên, kéo-thả tệp vào vùng làm việc, phím tắt chỉnh sửa chuẩn macOS, và nút chuyển nhanh ra trình duyệt ngoài.
- **FR-015**: Hệ thống MUST cung cấp bảng điều khiển nhật ký trực tiếp hiển thị các giai đoạn khởi tạo rõ ràng và cho phép người dùng tải mô hình AI đơn lẻ hoặc hàng loạt trực tiếp vào các danh mục của `MyDrive/ComfyUI_Data/models/` thông qua máy chủ từ xa mà không để lộ token trong nhật ký.
- **FR-016**: Hệ thống MUST công bố minh bạch yêu cầu gói Colab trả phí (Pro / Pro+ / Pay-as-you-go Compute Units) ngay trong giao diện thiết lập ban đầu và hướng dẫn sử dụng.

### Key Entities

- **Phiên Làm Việc (Session Lifecycle)**: Đại diện trạng thái vận hành hiện tại của ứng dụng từ lúc chưa kết nối, kiểm tra môi trường, chờ xác thực Colab, cấp phát GPU, chờ gắn Google Drive, chuẩn bị máy chủ, sẵn sàng làm việc, tự nối lại, đang dừng, đến trạng thái lỗi kèm ngữ cảnh khôi phục.
- **Cấu Hình Phần Cứng GPU (GPU Configuration)**: Đại diện loại GPU mục tiêu (T4, L4, G4, A100, H100) và tùy chọn bộ nhớ hệ thống cao (High-RAM).
- **Cấu Hình Ứng Dụng (App Preferences)**: Lưu giữ các tùy chọn người dùng gồm tên phiên mặc định, đường dẫn kho dữ liệu trên Drive (`MyDrive/ComfyUI_Data`), cổng cục bộ ưu tiên, ngưỡng tự dừng khi rảnh (phút), chế độ mở giao diện (trình duyệt ngoài / cửa sổ tích hợp), và các cờ bật/tắt cập nhật node hoặc đồng bộ đầu ra.
- **Chỉ Số Hoạt Động (Telemetry Snapshot)**: Ảnh chụp định kỳ tình trạng máy chủ gồm tên GPU, dung lượng VRAM đã dùng/tổng, RAM hệ thống, số tác vụ đang chạy, số tác vụ đang chờ, thời gian rảnh tích lũy và dấu thời gian cập nhật.
- **Phiên Colab Hiện Hữu (Active Colab Session)**: Thông tin tóm tắt một phiên đang tồn tại trên tài khoản của người dùng gồm tên phiên, loại GPU và trạng thái hoạt động dùng để nối lại hoặc dọn dẹp.
- **Tác Vụ Tải Mô Hình (Model Download Request)**: Thông tin tải mô hình đơn lẻ hoặc theo lô gồm URL nguồn, danh mục đích chuẩn hóa, tên tệp tùy chọn, và tùy chọn bỏ qua tệp đã tồn tại.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Người dùng có sẵn công cụ kết nối và kho `MyDrive/ComfyUI_Data` đã có gói sao lưu custom nodes có thể khởi chạy từ lúc bấm Bắt đầu đến khi mở được giao diện ComfyUI hoàn chỉnh trong vòng tối đa 90 giây (không tính thời gian thao tác nhập xác thực trên trình duyệt).
- **SC-002**: 100% dữ liệu hiện có trong `MyDrive/ComfyUI_Data/` (37 danh mục model, `input/`, `output/`, `user/default/workflows/`, gói sao lưu `.tar.zst`) được giữ nguyên vị trí, đọc/ghi hai chiều chính xác và không tạo ra thư mục sao chép thứ hai trên Google Drive.
- **SC-003**: Khi mạng cục bộ bị ngắt kết nối tạm thời (lên tới 3 phút) hoặc ứng dụng bị đóng rồi mở lại, 100% tác vụ đang xử lý trên GPU không bị hủy bởi sự kiện ngắt đường truyền và ứng dụng nối lại thành công với đúng một đường truyền duy nhất.
- **SC-004**: Bộ giám sát Compute Units phát hiện chính xác trạng thái rảnh, gửi thông báo trước 2 phút và tự động dừng máy chủ GPU trong vòng 30 giây sau khi chạm ngưỡng thời gian rảnh đã cấu hình; 100% thao tác thoát ứng dụng khi phiên đang mở đều nhận được cảnh báo xác nhận.
- **SC-005**: Việc giám sát trạng thái phần cứng và hàng đợi không mở thêm bất kỳ kết nối điều khiển từ xa bổ sung nào (0 kết nối thứ cấp) và độ trễ cập nhật hiển thị tối đa 5 giây.
- **SC-006**: Trong chế độ cửa sổ làm việc tích hợp, 100% các thao tác trọng yếu (nạp tệp ảnh/video đầu vào, lưu/đổi tên workflow, kéo-thả workflow, tải ảnh kết quả về máy và mở sang trình duyệt ngoài) hoàn thành không lỗi im lặng.

## Assumptions

- Người dùng sử dụng máy Mac chạy macOS 14.0 trở lên với kết nối Internet ổn định để thiết lập phiên ban đầu và sở hữu tài khoản Google Colab trả phí (Colab Pro, Pro+ hoặc có số dư Compute Units).
- Kho lưu trữ mã nguồn `ComfyUIonColab` trên GitHub vẫn là nguồn phát hành chính thống cho phần xử lý phía máy chủ GPU và tiếp tục duy trì cấu trúc `MyDrive/ComfyUI_Data`.
- Đường dẫn phân phối ứng dụng mặc định hướng tới người dùng cài đặt trực tiếp (chạy bản dựng Xcode cá nhân hoặc gói DMG phát hành ngoài Mac App Store) do giới hạn vận hành của ứng dụng cần truy cập trực tiếp công cụ hệ thống trên máy cục bộ.
- Các quy trình xác thực tương tác chính xác của công cụ điều phối Colab thực tế sẽ được kiểm chứng thực nghiệm một lần trên tài khoản thật trước khi hoàn thiện bộ phân tích đầu ra giao diện.
