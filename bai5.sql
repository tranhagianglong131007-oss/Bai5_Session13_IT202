USE RikkeiClinicDB;

/*
Sự kiện & thời điểm kích hoạt:
	Trigger cần chạy BEFORE INSERT trên bảng Service_Usages.
	Lý do: ta phải kiểm tra trạng thái ví và số dư trước khi ghi dữ liệu dịch vụ vào DB, để tránh ghi sai rồi mới chặn.

Biến cục bộ cần DECLARE:
	v_price -> hứng đơn giá dịch vụ từ bảng Services.
	v_balance -> hứng số dư hiện tại từ bảng Wallets.
	v_status -> hứng trạng thái ví (Active/Inactive).
*/

-- Trigger AutoDeductWallet
DELIMITER //

CREATE TRIGGER AutoDeductWallet
BEFORE INSERT ON Service_Usages
FOR EACH ROW
BEGIN
    DECLARE v_price DECIMAL(15,2);
    DECLARE v_balance DECIMAL(15,2);
    DECLARE v_status VARCHAR(20);

    -- Lấy giá dịch vụ
    SELECT price INTO v_price
    FROM Services
    WHERE service_id = NEW.service_id;

    -- Lấy thông tin ví bệnh nhân
    SELECT balance, status INTO v_balance, v_status
    FROM Wallets
    WHERE patient_id = NEW.patient_id;

    -- Kiểm tra trạng thái ví
    IF v_status = 'Inactive' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Thất bại: Ví trả trước đang bị khóa';
    END IF;

    -- Kiểm tra số dư
    IF v_balance < v_price THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Thất bại: Số dư ví không đủ để thanh toán';
    END IF;

    -- Gán giá thực tế vào Service_Usages
    SET NEW.actual_price = v_price;

    -- Trừ tiền trong ví
    UPDATE Wallets
    SET balance = balance - v_price
    WHERE patient_id = NEW.patient_id;
END //

DELIMITER ;

-- Giao dịch hợp lệ (Ví có tiền, trạng thái Active)
INSERT INTO Service_Usages(patient_id, service_id)
VALUES (101, 10);

SELECT * FROM Wallets WHERE patient_id = 101;

-- Thẻ khóa (Bệnh nhân có ví trạng thái Inactive).
INSERT INTO Service_Usages(patient_id, service_id)
VALUES (102, 10);

-- Cháy ví (Ví còn 50k, dịch vụ giá 200k)
INSERT INTO Service_Usages(patient_id, service_id)
VALUES (103, 20);
