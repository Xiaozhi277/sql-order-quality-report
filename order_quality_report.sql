-- =====================================================================
-- 项目：订单质量检查报告（Order Quality Check Report）
-- 作者：Rui
-- 数据库：fresh_wholesale_v2.db（虚构的生鲜批发公司数据，2026 年 9–10 月）
-- 工具：SQLite
-- 版本管理：Git
--
-- 目的：
--   A 部分：用 SQL 回答业务问题，了解订单和发货的整体情况
--   B 部分：像测试员一样检查数据质量，找出错误或可疑的数据
--
-- 写法规则：
--   1. 每题先写 SQL，跑出结果后自己检查：行数合理吗？数字合理吗？
--   2. 每个统计结果都要用 AS 起一个看得懂的名字
--   3. 分组时优先用 ID
--   4. 在每题下面的 "-- 结论：" 后写一两句话（中文就行，以后再翻译成英文）
-- =====================================================================


-- ---------------------------------------------------------------------
-- 热身（不放进最终报告，只是帮你找回感觉）
-- ---------------------------------------------------------------------

-- 热身 1：这个新数据库里，四张表各有多少行？（写 4 条 COUNT 查询）
select count(*) from customers; --12
select count(*) from orders; --200
select count(*) from shipments; --189
select count(*) from products; --12
-- 热身 2：订单的日期范围是从哪天到哪天？（一条查询，两个结果）
select min(order_date) as first_order_date, max(order_date) as last_order_date 
from orders; --2026-09-01, 2026-10-31


-- =====================================================================
-- A 部分：业务概况
-- =====================================================================

-- A1. 每种订单状态各有多少张订单？占全部订单的百分比是多少？
--     （保留 1 位小数，按订单数从多到少排序）

-- 结论：select status, count(*) as num_orders, round(100.0 * count(*)/200, 1) 
as order_distribution from orders group by status order by num_orders desc;

 status    num_orders  order_distribution
---------  ----------  ------------------
Delivered         156                78.0
Damaged            22                11.0
Short              11                 5.5
Pending            10                 5.0
delivered           1                 0.5

-- 结论：78% 的订单正常交付；问题订单（Damaged + Short）共 33 张，占 16.5%，
--       其中货损（11%）是缺货（5.5%）的两倍，应优先关注.
--       另外发现 1 张订单状态写成小写 "delivered"，与 "Delivered" 不统一，见 B6.



-- A2. 9 月和 10 月各有多少张订单？总订货量（箱数）各是多少？

-- 结论：
select 
    case 
        when strftime('%m', order_date) = '09' then '09month' 
        when strftime('%m', order_date) = '10' then '10month' 
        else 'others_month' 
    end as order_month, 
    count(*) as order_count, 
    sum(quantity) as total_quantity
from orders 
group by order_month;

SELECT strftime('%m', order_date) AS order_month,
       COUNT(*) AS order_count,
       SUM(quantity) AS total_quantity
FROM orders
GROUP BY order_month;
-- 结论：9 月 107 张订单、8345 箱；10 月 93 张、7547 箱，订单数下降约 13%。
--       但两个月只是两个数据点，且 10 月末还有订单未完成，
--       不足以判断业务在下滑，需要更多月份的数据才能看出趋势。



-- A3. 订单总金额（数量 × 单价）最高的 5 个客户是谁？金额保留 2 位小数。

-- 结论：

select
    c.customer_name, round(sum(o.quantity * p.unit_price), 2) as price_amount 
from orders o
join customers c on o.customer_id = c.customer_id
join products p on o.product_id = p.product_id
group by c.customer_id
order by price_amount desc
limit 5;

-- 结论：金额最高的 5 个客户中，餐厅占 4 个（Harbour Bistro 6433.2 居首），
--       说明餐厅客户是主要收入来源，值得重点维护。
--       注：此金额尚未排除数据质量问题（见 B3、B4），可能有偏差。

-- A4. 每个司机：跑了几趟、平均每趟拉几个托盘（保留 1 位小数）、
--     几次返场晚于 17:00。按趟数从多到少排序。


-- 结论-- 结论：Alex 跑得最多（41 趟），晚归比例也最低（14.6%）。
--       Daniel 晚归比例最高（41.7%），虽然晚归次数和 Farah 相同，
--       但他只跑了 24 趟，建议了解其路线是否过远或排班是否不合理。
select driver_name, count(*) as trip_count, 
        round(avg(pallets), 1) as avg_pallets, 
        sum(case when return_time > '17:00' then 1 else 0 end) as late_back, 
        round(100.0 * sum(case when return_time > '17:00' then 1 else 0 end) / count(*), 1) as late_back_percent 
from shipments 
group by driver_name 
order by late_back desc;



-- A5. 下单到发货间隔几天？每种天数各有多少张订单？
--     再单独算出平均间隔天数（保留 2 位小数）。

-- 结论：
-- 日期录错了：比如手工输入时把 09-03 打成了 08-30
-- 发货记录关联错了订单：这条发货其实属于另一张订单
-- 系统 bug：比如订单被修改后，下单日期被错误地改成了更晚的日期
SELECT julianday(s.ship_date) - julianday(o.order_date) AS gap_days,
       COUNT(*) AS order_count
FROM orders o
JOIN shipments s ON o.order_id = s.order_id
GROUP BY gap_days
ORDER BY gap_days;

SELECT ROUND(AVG(julianday(s.ship_date) - julianday(o.order_date)), 2) AS avg_gap_days
FROM orders o
JOIN shipments s ON o.order_id = s.order_id
WHERE julianday(s.ship_date) >= julianday(o.order_date);

SELECT ROUND(AVG(CASE WHEN julianday(s.ship_date) >= julianday(o.order_date)
                      THEN julianday(s.ship_date) - julianday(o.order_date)
                 END), 2) AS avg_gap_days
FROM orders o
JOIN shipments s ON o.order_id = s.order_id;

-- 结论：下单到发货平均间隔 1.07 天（排除 B2 发现的异常数据后为 1.09 天）。
--       37% 的订单当天发货，69% 在 1 天内发出；但有 21 张（约 11%）等了 3–4 天，
--       建议查看这些订单是否集中在某些客户、商品或日期。

-- =====================================================================
-- B 部分：数据质量检查
-- 写法要求：每条查询都写成"查出有问题的数据"。
--   结果为空  = 检查通过
--   有结果    = 发现问题，在结论里写清楚是哪几条、问题是什么
-- =====================================================================

-- B1. 订单状态不是 Pending，却没有发货记录的订单

-- 结论：-- 结论：发现 2 张订单（2037、2118）状态为 Delivered，但没有发货记录。
--       可能是发货记录漏录或被误删，也可能是订单状态被错误标记为已送达。
--       需要和仓库核对这两张订单是否真的已发货。

select * 
from orders o 
join shipments s on o.order_id = s.order_id 
where o.status = 'Pending';

SELECT o.order_id, o.order_date, o.status
FROM orders o
LEFT JOIN shipments s ON o.order_id = s.order_id
WHERE s.order_id IS NULL
  AND o.status != 'Pending';


-- B2. 发货日期早于下单日期的订单（不可能发生的情况）

-- 结论：

SELECT o.order_id, o.order_date, s.ship_date,
       julianday(s.ship_date) - julianday(o.order_date) AS gap_days
FROM orders o
JOIN shipments s ON o.order_id = s.order_id
WHERE julianday(s.ship_date) < julianday(o.order_date);


-- B3. 数量小于等于 0 的订单

-- 结论：-- 结论：发现 2 张订单数量异常：2090 数量为 0，2151 数量为 -12。
--       两张状态均为 Delivered，与"已送达"矛盾。
--       2151 可能是退货被误录为订单，或输入时多了负号。
--       这两张已被计入 A2 订货总量和 A3 客户金额，会使结果偏低。
--       建议在系统中限制订货数量必须大于 0。
SELECT order_id, customer_id, order_date, quantity, status
FROM orders
WHERE quantity <= 0;

-- B4. 订单里的客户 ID 在客户表里找不到的订单
--     （提示：想想 B1 用的是哪种 JOIN）

-- 结论：-- 结论：订单 2173 的客户 ID 为 99，在客户表中不存在（"孤儿订单"）。
--       该订单数量为 135 箱，状态为 Delivered——货已送出，却不知道送给了谁、找谁收款。
--       A3 使用普通 JOIN，此订单被自动排除，未计入任何客户的金额。
--       建议核查客户 ID 是否录错，并在系统中限制只能选择已存在的客户。
SELECT o.order_id, o.customer_id, o.order_date, o.quantity, o.status
FROM orders o
LEFT JOIN customers c ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

-- B5. 同一张订单有多条发货记录的情况
--     （提示：按订单分组后，筛选"组里超过 1 行"的——这里需要一个新关键词，
--      写到这题时问我）

---- 结论：订单 2045 有 2 条发货记录（shipment_id 45 和 191），
--       日期、返场时间、托盘数完全相同，只有司机不同（Alex / Ben）。
--       可能是同一次发货被重复登记，或 191 号记录的订单号填错。
--       191 号是表中最后录入的记录，重复登记的可能性较大。
--       此问题也使 A4 中 Ben 的趟数可能多算 1 趟。需与仓库核实。
SELECT order_id, COUNT(*) AS shipment_count
FROM shipments
GROUP BY order_id
HAVING COUNT(*) > 1;



-- B6. 订单状态的写法是否统一？（先看看一共有哪几种不同的写法）

-- 结论：
SELECT DISTINCT status FROM orders;

SELECT order_id, order_date, status
FROM orders
WHERE status NOT IN ('Delivered', 'Short', 'Damaged', 'Pending');

-- 结论：订单状态共出现 5 种写法，其中订单 2102 的状态为小写 "delivered"，
--       与标准写法 "Delivered" 不一致。
--       影响：A1 中它被单独统计为一种状态；任何用 status = 'Delivered' 的查询都会漏掉它。
--       建议：将状态改为下拉选择，不允许手动输入。


-- B7. 发货记录里有没有缺少返场时间的？

-- 结论：-- 结论：发货记录 123（订单 2129，司机 Daniel，2026-09-23）缺少返场时间。
--       A4 中该趟未被计为晚归，因此 Daniel 的晚归比例（41.7%）可能被低估。
--       建议将返场时间设为必填项。
SELECT *
FROM shipments
WHERE return_time IS NULL OR return_time = '';


-- =====================================================================
-- 总结（全部做完后写）
-- =====================================================================
-- 1. 业务方面最值得注意的 2–3 个发现：

---- 1. 业务方面最值得注意的发现：
--    - 问题订单（Damaged + Short）占 16.5%，其中货损（11%）是缺货的两倍，应优先改进包装和装卸。
--    - 司机 Daniel 晚归比例 41.7%，远高于其他司机（最低的 Alex 为 14.6%），且有一趟缺少返场时间，
--      实际比例可能更高，建议检查其路线和排班。
--    - 约 11% 的订单要等 3–4 天才发货，值得找出原因。


-- 2. 一共发现几类数据问题？分别是什么？

-- 2. 一共发现 7 类、9 条数据问题：
--    - 已送达但没有发货记录：2 张（2037、2118）
--    - 先发货后下单：1 张（2064）
--    - 数量为 0 或负数：2 张（2090、2151）
--    - 客户不存在的"孤儿订单"：1 张（2173）
--    - 发货记录重复：1 张（2045）
--    - 状态写法不统一：1 张（2102）
--    - 缺少返场时间：1 条发货记录（123）

--
-- 3. 如果你是这家公司的数据负责人，你建议先修哪个问题？为什么？
---- 3. 建议先修的问题：孤儿订单 2173。
--    原因：135 箱货已经送出，却不知道送给了哪个客户，会直接造成收不到款；
--    而且它在所有按客户统计的报表里都被悄悄丢掉，影响面最大。
--    长期看，建议在系统中加入输入限制（数量必须大于 0、客户和状态只能从下拉列表选择、
--    返场时间必填），从源头防止这类错误。
