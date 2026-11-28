create table if not exists eligibility (member_id varchar(40) primary key, eligible boolean not null);
insert into eligibility values ('M001',true),('M002',false),('M003',true) on conflict do nothing;
