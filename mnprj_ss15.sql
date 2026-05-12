create database mini_social_network;
use mini_social_network;

-- tạo bảng

create table users(
    user_id int primary key auto_increment,
    username varchar(50) not null unique,
    password varchar(255) not null,
    email varchar(100) not null unique,
    created_at datetime default current_timestamp
);

create table posts(
    post_id int primary key auto_increment,
    user_id int not null,
    content text not null,
    like_count int default 0,
    comment_count int default 0,
    created_at datetime default current_timestamp,
    foreign key (user_id) references users(user_id)
);

create table comments(
    comment_id int primary key auto_increment,
    user_id int not null,
    post_id int not null,
    content text not null,
    created_at datetime default current_timestamp,
    foreign key (user_id) references users(user_id),
    foreign key (post_id) references posts(post_id)
);

create table likes(
    like_id int primary key auto_increment,
    user_id int not null,
    post_id int not null,
    created_at datetime default current_timestamp,
    foreign key (user_id) references users(user_id),
    foreign key (post_id) references posts(post_id),
    unique(user_id, post_id)
);

create table friends(
    friend_ship_id int primary key auto_increment,
    user_id int not null,
    friend_id int not null,
    created_at datetime default current_timestamp,
    foreign key (user_id) references users(user_id),
    foreign key (friend_id) references users(user_id)
);

create table post_logs(
    log_id int primary key auto_increment,
    post_id int,
    post_content text,
    deleted_at datetime default current_timestamp
);

-- fulltext index

alter table posts
add fulltext(content);

-- mock data

insert into users(username, password, email)
values
('an', '123456', 'an@gmail.com'),
('binh', '123456', 'binh@gmail.com'),
('cuong', '123456', 'cuong@gmail.com');

insert into posts(user_id, content)
values
(1, 'hello world'),
(2, 'mysql transaction'),
(3, 'trigger trong mysql');

insert into likes(user_id, post_id)
values
(1, 2),
(2, 1);

insert into comments(user_id, post_id, content)
values
(1, 1, 'bai viet hay'),
(2, 2, 'cam on');

insert into friends(user_id, friend_id)
values
(1, 2),
(2, 3);

-- chức năng 1
-- view hồ sơ

create view view_user_info as
select
    user_id,
    username,
    email,
    created_at
from users;

-- chức năng 2
-- đăng ký tài khoản

delimiter //

create procedure sp_add_user(
    in p_username varchar(50),
    in p_password varchar(255),
    in p_email varchar(100)
)
begin

    declare v_count int;

    select count(*)
    into v_count
    from users
    where username = p_username
    or email = p_email;

    if v_count > 0 then

        select 'loi: username hoac email da ton tai' as message;

    else

        insert into users(username, password, email)
        values(p_username, p_password, p_email);

        select 'dang ky thanh cong' as message;

    end if;

end //

delimiter ;

-- chức năng 3
-- trigger tự động đếm tương tác

delimiter //

create trigger tg_after_like_insert
after insert on likes
for each row
begin

    update posts
    set like_count = like_count + 1
    where post_id = new.post_id;

end //

create trigger tg_after_like_delete
after delete on likes
for each row
begin

    update posts
    set like_count =
        case
            when like_count > 0 then like_count - 1
            else 0
        end
    where post_id = old.post_id;

end //

create trigger tg_after_comment_insert
after insert on comments
for each row
begin

    update posts
    set comment_count = comment_count + 1
    where post_id = new.post_id;

end //

create trigger tg_after_comment_delete
after delete on comments
for each row
begin

    update posts
    set comment_count =
        case
            when comment_count > 0 then comment_count - 1
            else 0
        end
    where post_id = old.post_id;

end //

delimiter ;

-- chức năng 4
-- thống kê hoạt động

delimiter //

create procedure sp_user_activity_report()
begin

    select
        u.user_id,
        u.username,
        count(distinct p.post_id) as total_posts,
        count(distinct l.like_id) as total_likes,
        count(distinct c.comment_id) as total_comments
    from users u
    left join posts p
        on u.user_id = p.user_id
    left join likes l
        on u.user_id = l.user_id
    left join comments c
        on u.user_id = c.user_id
    group by u.user_id, u.username;

end //

delimiter ;

-- chức năng 5
-- xóa tài khoản toàn vẹn

delimiter //

create procedure sp_delete_user(
    in p_user_id int
)
begin

    declare exit handler for sqlexception
    begin
        rollback;

        select 'xoa tai khoan that bai' as message;
    end;

    start transaction;

    delete from likes
    where user_id = p_user_id
    or post_id in (
        select post_id
        from posts
        where user_id = p_user_id
    );

    delete from comments
    where user_id = p_user_id
    or post_id in (
        select post_id
        from posts
        where user_id = p_user_id
    );

    delete from friends
    where user_id = p_user_id
    or friend_id = p_user_id;

    delete from posts
    where user_id = p_user_id;

    delete from users
    where user_id = p_user_id;

    commit;

    select 'xoa tai khoan thanh cong' as message;

end //

delimiter ;

-- chức năng 6
-- kiểm soát kết bạn

delimiter //

create trigger tg_before_friend_insert
before insert on friends
for each row
begin

    declare v_count int;

    -- tự kết bạn

    if new.user_id = new.friend_id then

        signal sqlstate '45000'
        set message_text = 'loi: khong the ket ban voi chinh minh';

    end if;

    -- trùng dữ liệu

    select count(*)
    into v_count
    from friends
    where user_id = new.user_id
    and friend_id = new.friend_id;

    if v_count > 0 then

        signal sqlstate '45000'
        set message_text = 'loi: da ton tai moi quan he ban be';

    end if;

    -- đảo chiều lời mời

    select count(*)
    into v_count
    from friends
    where user_id = new.friend_id
    and friend_id = new.user_id;

    if v_count > 0 then

        signal sqlstate '45000'
        set message_text = 'loi: loi moi dao chieu da ton tai';

    end if;

end //

delimiter ;

-- chức năng mở rộng
-- audit log bài viết

delimiter //

create trigger tg_after_post_delete
after delete on posts
for each row
begin

    insert into post_logs(
        post_id,
        post_content
    )
    values(
        old.post_id,
        old.content
    );

end //

delimiter ;

-- kiểm thử

select * from view_user_info;

call sp_add_user(
    'dung',
    '123456',
    'dung@gmail.com'
);

call sp_user_activity_report();

call sp_delete_user(3);

delete from posts
where post_id = 1;

select * from post_logs;