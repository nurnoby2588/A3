# EventHive Database Design & SQL Queries


## Project Overview
EventHive is a postgreSQL database for and event ticketing platform. Organizers run event and users book tickets form them. One booking can cover several tickets, and a cancelled booking keeps its record but released it seats. The database answers two questions an organizer cares about : which events have never received a booking, and how much each popular event has earned from confirmed bookings.


## Files

| File | Purpose |
|---|---|
| `README.md` | This document: design, relationships and query explanations |
| `queries.sql` | The four required reports, in order, labelled `-- Query 1` to `-- Query 4` |

## Design Considerations
 
- The database have three tables: `users`, `events` and `bookings`.
- Every table have an `id` primary key (identity column) and `created_at` / `updated_at` timestamps. `created_at` and `updated_at` fill in automatically, and a trigger refreshes `updated_at` whenever a row changes.
- All fields are the `NOT NULL`. Defaults are used where the rules give one: role defaults to `attendee`, booking status defaults to `confirmed`.
- Roles and booking statuses use `CHECK` constraints instead of ENUM types, so the allowed values are easy to change later.
- Money is stored as `NUMERIC(10,2)`, never as a floating-point type, so amounts always have exactly two decimal places.
- Event dates use `TIMESTAMPTZ`, so a time such as `2027-02-01 09:00:00+06` means the same moment whatever the session time zone is.
- Event capacity must be positive. Available seats must stay between 0 and `total_seats`, inclusive. An event starts with all seats available when `available_seats` is not supplied.
- The price can be zero but never negative.
- A booking reserves at least one ticket. A user can book the same event more than once, so there is no unique constraint on (event, attendee).
- Event titles are not unique, because different events can share a title.
- `bookings.total_price` is a snapshot of tickets × ticket price at the time of booking. Later price changes to the event do not change old bookings.
- A trigger stops an organizer from booking tickets for their own event. Organizers can still book events run by someone else.
- Passwords are stored as hashes, never as plain text.
- Foreign keys use `ON DELETE RESTRICT`, so an event with bookings (or a user with events or bookings) cannot be deleted by accident and booking history is preserved.
- Changing `available_seats` when a booking is made or cancelled is application logic and is not automated by a trigger. The sample dataset already contains seat counts that reflect its bookings, so a trigger that reduced seats again on insert would break it.

## Database Tables
 
### Users Table
Stores everyone who has an account.
 
- `id` (Primary Key, auto-generated)
- `name` (required)
- `email` (Unique, required)
- `password` (required, hashed)
- `role` (`attendee` or `organizer`, default `attendee`)
- `created_at`, `updated_at`(default now)

### Events Table
Stores the events that organizers run.
 
- `id` (Primary Key, auto-generated)
- `title` (required, not unique)
- `description` (required)
- `category` (required)
- `date` (`TIMESTAMPTZ`, required)
- `location` (required)
- `total_seats` (greater than 0)
- `available_seats` (between 0 and `total_seats`)
- `price` (0 or more, `NUMERIC(10,2)`)
- `organizer_id` (Foreign Key referencing `users.id`)
- `created_at`, `updated_at`(default now)

### Bookings Table
Stores every time a user books tickets for an event. It links users and events.
 
- `id` (Primary Key, auto-generated)
- `event_id` (Foreign Key referencing `events.id`)
- `attendee_id` (Foreign Key referencing `users.id`)
- `tickets_booked` (1 or more)
- `total_price` (0 or more, fixed at booking time)
- `status` (`confirmed` or `cancelled`, default `confirmed`)
- `created_at`, `updated_at`(default now)

## Table Relationships
 
| Relationship | Forward | Reverse | Meaning |
|---|:---:|:---:|---|
| User organizes events | 1:N | N:1 | An organizer can run zero or more events. Each event has one organizer. |
| User makes bookings | 1:N | N:1 | A user can make zero or more bookings. Each booking belongs to one user. |
| Event receives bookings | 1:N | N:1 | An event can have zero or more bookings. Each booking is for one event. |
| Users ↔ Events (attendance) | M:N | M:N | A user can attend many events and an event can have many attendees. The `bookings` table sits in the middle and holds the extra data: tickets, price and status. |
 
The organizer relationship (`events.organizer_id`) is separate from attendance (`bookings`).


## ERD
 
ERD link: https://drive.google.com/file/d/1EI9zwucCktszJtCUmY8SiAr09uH2dkUA/view?usp=sharing

## queries.sql Explanation
All four queries are in `queries.sql`, in order.

### Query 1: INNER JOIN (booking history)
**Requirement:** show every booking with the attendee's name and the event's title, lowest booking ID first.
 
`bookings` is joined to `users` through `attendee_id` and to `events` through `event_id`, both with `INNER JOIN`. Foreign keys guarantee every booking has a valid user and event, so no booking is lost. Cancelled bookings are included because there is no status filter. `ORDER BY b.id ASC` gives the required order.

### Query 2: NOT EXISTS (events with no booking history)
**Requirement:** find events that have never received a booking.
 
For each event, the inner `SELECT` looks for any row in `bookings` that points to it. `NOT EXISTS` keeps the event only when that search finds nothing. The status is deliberately not checked: an event whose bookings were all cancelled still has booking history, so it is not listed. The result is sorted by event ID.
 
### Query 3: WHERE, AND, ORDER BY (available tech events)
**Requirement:** list tech events with at least one free seat that start on or after 1 February 2027, 09:00 in Dhaka.
 
Three conditions are joined with `AND`: the category is `tech`, `available_seats > 0`, and the start is `>= TIMESTAMPTZ '2027-02-01 09:00:00+06'`. The cutoff carries its own `+06` offset, so the result is the same on any day and in any session time zone, and an event starting exactly at the cutoff is included. The result is sorted by start time, then event ID.
 
### Query 4: WHERE, GROUP BY, HAVING, COUNT, SUM (ticket sales and revenue)
**Requirement:** for events with more than two confirmed bookings, show the number of confirmed bookings, tickets sold and revenue, highest revenue first.
 
- `WHERE b.status = 'confirmed'` removes cancelled bookings before grouping, because `WHERE` filters rows.
- `GROUP BY e.id, e.title` makes one group per event. Grouping by ID keeps two events with the same title separate.
- `COUNT(b.id)` counts confirmed bookings, and `SUM(b.tickets_booked)` adds the tickets, because one booking can cover several tickets.
- `SUM(b.total_price)` adds the price stored at booking time, so a later price change does not alter the revenue.
- `HAVING COUNT(b.id) > 2` removes groups with two or fewer confirmed bookings, because `HAVING` filters groups after the aggregates are calculated.
- `ORDER BY revenue DESC, e.id ASC` shows the highest revenue first and breaks ties with the smaller event ID.
 
---
 
## How to Run
 
```bash
createdb eventhive
psql -d eventhive -f schema.sql
# optional: load the official sample data, then
psql -d eventhive -f queries.sql
```
 
The queries were tested in PostgreSQL 16 against the official sample dataset (5 users, 7 events, 15 bookings), and the output matches the expected results for column names, row order and values.
 
---
 
 
## Viva Video
 
Video link: https://drive.google.com/drive/folders/1JyVaUYYI79imE2KvohJ-jS8wiB4LH16e