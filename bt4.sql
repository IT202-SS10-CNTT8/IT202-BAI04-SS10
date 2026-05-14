create database bt2_ss10;
use bt2_ss10;

-- 1. THIẾT KẾ BẢNG VÀ GIẢ LẬP DỮ LIỆU
-- xóa bảng cũ nếu tồn tại
drop table if exists pharmacy_inventory;

-- tạo bảng kho dược phẩm
create table pharmacy_inventory (
    inventory_id int primary key auto_increment,
    drug_name varchar(100),
    batch_number varchar(50),
    expiry_date date,
    quantity int,
    created_at timestamp default current_timestamp
);

-- tạo procedure để chèn nhanh dữ liệu giả lập (ví dụ chèn 100.000 dòng để test máy cá nhân)
-- lưu ý: trong thực tế bài toán yêu cầu 2 triệu dòng, quy trình tương tự
drop procedure if exists seed_pharmacy_data;
delimiter //
create procedure seed_pharmacy_data()
begin
    declare i int default 1;
    set autocommit = 0;
    while i <= 100000 do
        insert into pharmacy_inventory (drug_name, batch_number, expiry_date, quantity) 
        values (
            case 
                when i % 3 = 0 then 'paracetamol 500mg'
                when i % 3 = 1 then 'amoxicillin'
                else 'vitamin c'
            end,
            concat('batch-', i),
            date_add('2024-01-01', interval floor(rand() * 1000) day),
            floor(rand() * 1000)
        );
        if i % 10000 = 0 then commit; end if;
        set i = i + 1;
    end while;
    commit;
    set autocommit = 1;
end //
delimiter ;

call seed_pharmacy_data();

-- 2. TRIỂN KHAI VÀ SO SÁNH INDEX

-- THỬ NGHIỆM VỚI INDEX ĐƠN LẺ
create index idx_drug_name on pharmacy_inventory(drug_name);
create index idx_expiry_date on pharmacy_inventory(expiry_date);

-- kiểm tra bằng explain
-- kết quả: mysql thường chỉ dùng 1 index (idx_drug_name) và vẫn phải tốn công lọc expiry_date
explain select * from pharmacy_inventory 
where drug_name = 'paracetamol 500mg' and expiry_date < '2025-12-31';

--  TỐI ƯU VỚI COMPOSITE INDEX (INDEX KẾT HỢP)
drop index idx_drug_name on pharmacy_inventory;
drop index idx_expiry_date on pharmacy_inventory;

-- tạo chỉ mục kết hợp trên cả 2 cột thường xuyên đi cùng nhau
create index idx_drug_expiry on pharmacy_inventory(drug_name, expiry_date);

-- kiểm tra lại bằng explain
-- kết quả: dùng trọn vẹn idx_drug_expiry (hiệu năng tối ưu nhất)
explain select * from pharmacy_inventory 
where drug_name = 'paracetamol 500mg' and expiry_date < '2025-12-31';

-- 3. XỬ LÝ TÌM KIẾM NÂNG CAO (GIẢI QUYẾT VẤN ĐỀ LIKE)

-- minh chứng index bị vô hiệu hóa khi dùng % ở đầu
-- kết quả: type = ALL (quét toàn bộ bảng, cực chậm)
explain select * from pharmacy_inventory where drug_name like '%para%';

-- GIẢI PHÁP 1: Tối ưu cấu trúc LIKE (nếu tìm theo chữ cái bắt đầu)
-- kết quả: index vẫn hoạt động (range scan)
explain select * from pharmacy_inventory where drug_name like 'para%';

-- GIẢI PHÁP 2: Sử dụng Full-text Search cho bảng lớn
-- tạo chỉ mục toàn văn
alter table pharmacy_inventory add fulltext(drug_name);

-- truy vấn dùng full-text (tốc độ vượt trội cho bảng triệu dòng)
explain select * from pharmacy_inventory 
where match(drug_name) against('paracetamol' in boolean mode);