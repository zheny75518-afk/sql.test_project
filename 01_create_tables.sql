CREATE TABLE customers (
customer_id INTEGER PRIMARY KEY,
name VARCHAR(100) NOT NULL,
city VARCHAR(100) NOT NULL,
registration_date DATE NOT NULL
);

CREATE TABLE orders (
order_id INTEGER PRIMARY KEY,
customer_id INTEGER NOT NULL,
order_date DATE NOT NULL,
status VARCHAR(20) NOT NULL,
FOREIGN KEY (customer_id)
	REFERENCES customers(customer_id)
	ON DELETE RESTRICT
	ON UPDATE CASCADE
);

CREATE TABLE products (
product_id INTEGER PRIMARY KEY,
product_name VARCHAR(100) NOT NULL,
category VARCHAR(100) NOT NULL,
price NUMERIC(10,2) CHECK(price >= 0) NOT NULL
); 

CREATE TABLE order_items (
item_id INTEGER PRIMARY KEY,
order_id INTEGER NOT NULL,
product_id INTEGER NOT NULL,
quantity INTEGER CHECK(quantity > 0) NOT NULL,
unit_price NUMERIC(10,2) CHECK(unit_price >= 0) NOT NULL,
FOREIGN KEY (order_id)
	REFERENCES orders(order_id)
	ON DELETE CASCADE
	ON UPDATE CASCADE,
FOREIGN KEY (product_id)
	REFERENCES products(product_id)
	ON DELETE RESTRICT
	ON UPDATE CASCADE
);
