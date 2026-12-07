create or replace function ginzburg_food.get_statistic()
returns table (
    restaurant_name varchar(100),
    best_product_name varchar(100),
    total_amount numeric(8,2),
    avg_amount numeric(8,2),
    best_user varchar(50)
)
language sql
as $$
    with delivered_orders as materialized (
        select
            o.order_id,
            o.restaurant_id,
            o.total_amount,
            c.login
        from ginzburg_food."order" o
        join ginzburg_food.client c
            on c.client_id = o.client_id
        where o.status = 'доставлен'
    ),
    restaurant_totals as (
        select
            restaurant_id,
            sum(total_amount) as total_amount,
            avg(total_amount) as avg_amount
        from delivered_orders
        group by restaurant_id
    ),
    product_totals as (
        select
            d.restaurant_id,
            p.product_id,
            p.product_name,
            sum(os.quantity) as quantity
        from delivered_orders d
        join ginzburg_food.order_structure os
            on os.order_id = d.order_id
        join ginzburg_food.product p
            on p.product_id = os.product_id
           and p.restaurant_id = d.restaurant_id
        group by d.restaurant_id, p.product_id, p.product_name
    ),
    product_maxima as (
        select
            restaurant_id,
            max(quantity) as max_quantity
        from product_totals
        group by restaurant_id
    ),
    best_products as (
        select
            pt.restaurant_id,
            min(pt.product_name) as product_name
        from product_totals pt
        join product_maxima pm
            on pm.restaurant_id = pt.restaurant_id
           and pm.max_quantity = pt.quantity
        group by pt.restaurant_id
    ),
    user_totals as (
        select
            restaurant_id,
            login,
            count(*) as order_count
        from delivered_orders
        group by restaurant_id, login
    ),
    user_maxima as (
        select
            restaurant_id,
            max(order_count) as max_order_count
        from user_totals
        group by restaurant_id
    ),
    best_users as (
        select
            ut.restaurant_id,
            min(ut.login) as login
        from user_totals ut
        join user_maxima um
            on um.restaurant_id = ut.restaurant_id
           and um.max_order_count = ut.order_count
        group by ut.restaurant_id
    )
    select
        r.restaurant_name,
        bp.product_name as best_product_name,
        rt.total_amount,
        rt.avg_amount,
        bu.login as best_user
    from ginzburg_food.restaurant r
    left join restaurant_totals rt
        on rt.restaurant_id = r.restaurant_id
    left join best_products bp
        on bp.restaurant_id = r.restaurant_id
    left join best_users bu
        on bu.restaurant_id = r.restaurant_id
    order by r.restaurant_name;
$$;
