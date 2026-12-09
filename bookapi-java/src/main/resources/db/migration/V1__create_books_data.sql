CREATE TABLE books_data (
    id BIGINT NOT NULL AUTO_INCREMENT,
    title VARCHAR(255),
    description VARCHAR(255),
    author VARCHAR(255),
    publisher VARCHAR(255),
    published BIT NOT NULL,
    PRIMARY KEY (id)
);
