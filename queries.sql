--EventHive queries.sql
-- Database: PostgreSQL
-- Tables used: users, events, bookings


-- Query 1
-- Booking history 
SELECT
    b.id AS booking_id,
    u.name AS attendee_name,
    b.event_id,
    e.title AS event_title,
    b.tickets_booked,
    b.total_price,
    b.status
FROM
    bookings AS b
    INNER JOIN users AS u ON u.id = b.attendee_id
    INNER JOIN events AS e ON e.id = b.event_id
ORDER BY b.id ASC;

-- Query 2
-- Events with no booking history

SELECT
    e.id AS event_id,
    e.title,
    e.category
FROM events e
WHERE NOT EXISTS (
    SELECT 1
    FROM bookings b
    WHERE b.event_id = e.id

) ORDER BY e.id ASC;
-- Query 3 
--Available tech events
SELECT
    id AS event_id,
    title,
    available_seats,
    price
FROM events
WHERE
    category = 'tech'
    AND available_seats >= 1
    AND date >= '2027-02-01 09:00:00+06'
ORDER BY date ASC, id ASC;
-- Query 4 
--Ticket sales and revenue
SELECT
    e.id AS event_id,
    e.title,
    count(*) AS confirmed_bookings,
    sum(b.tickets_booked) AS tickets_sold,
    sum(b.total_price) AS revenue
FROM events AS e
    JOIN bookings AS b ON b.event_id = e.id
WHERE
    b.status = 'confirmed'
GROUP BY
    e.id,
    e.title
HAVING
    count(*) > 2
ORDER BY revenue DESC, e.id ASC;