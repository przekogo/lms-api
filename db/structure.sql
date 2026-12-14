SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: ar_internal_metadata; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ar_internal_metadata (
    key character varying NOT NULL,
    value character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: authors; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.authors (
    id bigint NOT NULL,
    name text NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT authors_name_not_blank CHECK ((name ~ '[^[:space:]]'::text))
);


--
-- Name: authors_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.authors_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: authors_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.authors_id_seq OWNED BY public.authors.id;


--
-- Name: book_copies; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.book_copies (
    id bigint NOT NULL,
    book_id bigint NOT NULL,
    serial_number text NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    retired_at timestamp(6) without time zone,
    CONSTRAINT book_copies_serial_format CHECK ((serial_number ~ '^[0-9]{6}$'::text))
);


--
-- Name: book_copies_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.book_copies_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: book_copies_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.book_copies_id_seq OWNED BY public.book_copies.id;


--
-- Name: books; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.books (
    id bigint NOT NULL,
    author_id bigint NOT NULL,
    title text NOT NULL,
    available_copies_count integer DEFAULT 0 NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    retired_at timestamp(6) without time zone,
    CONSTRAINT books_nonnegative_availability CHECK ((available_copies_count >= 0)),
    CONSTRAINT books_title_not_blank CHECK ((title ~ '[^[:space:]]'::text))
);


--
-- Name: books_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.books_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: books_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.books_id_seq OWNED BY public.books.id;


--
-- Name: loan_reminders; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.loan_reminders (
    id bigint NOT NULL,
    loan_id bigint NOT NULL,
    kind character varying NOT NULL,
    sent_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT loan_reminder_kind CHECK (((kind)::text = ANY ((ARRAY['upcoming_due'::character varying, 'due_today'::character varying])::text[])))
);


--
-- Name: loan_reminders_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.loan_reminders_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: loan_reminders_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.loan_reminders_id_seq OWNED BY public.loan_reminders.id;


--
-- Name: loans; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.loans (
    id bigint NOT NULL,
    book_copy_id bigint NOT NULL,
    reader_id bigint NOT NULL,
    borrowed_at timestamp(6) without time zone NOT NULL,
    due_on date NOT NULL,
    returned_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT loans_return_order CHECK ((returned_at >= borrowed_at))
);


--
-- Name: loans_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.loans_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: loans_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.loans_id_seq OWNED BY public.loans.id;


--
-- Name: readers; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.readers (
    id bigint NOT NULL,
    full_name text NOT NULL,
    card_number text NOT NULL,
    email text NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT readers_card_format CHECK ((card_number ~ '^[0-9]{6}$'::text)),
    CONSTRAINT readers_email_trimmed CHECK (((email <> ''::text) AND (email !~ '^[[:space:]]|[[:space:]]$'::text))),
    CONSTRAINT readers_name_present CHECK ((full_name ~ '[^[:space:]]'::text))
);


--
-- Name: readers_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.readers_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: readers_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.readers_id_seq OWNED BY public.readers.id;


--
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.schema_migrations (
    version character varying NOT NULL
);


--
-- Name: authors id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.authors ALTER COLUMN id SET DEFAULT nextval('public.authors_id_seq'::regclass);


--
-- Name: book_copies id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.book_copies ALTER COLUMN id SET DEFAULT nextval('public.book_copies_id_seq'::regclass);


--
-- Name: books id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.books ALTER COLUMN id SET DEFAULT nextval('public.books_id_seq'::regclass);


--
-- Name: loan_reminders id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loan_reminders ALTER COLUMN id SET DEFAULT nextval('public.loan_reminders_id_seq'::regclass);


--
-- Name: loans id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loans ALTER COLUMN id SET DEFAULT nextval('public.loans_id_seq'::regclass);


--
-- Name: readers id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.readers ALTER COLUMN id SET DEFAULT nextval('public.readers_id_seq'::regclass);


--
-- Name: ar_internal_metadata ar_internal_metadata_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ar_internal_metadata
    ADD CONSTRAINT ar_internal_metadata_pkey PRIMARY KEY (key);


--
-- Name: authors authors_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.authors
    ADD CONSTRAINT authors_pkey PRIMARY KEY (id);


--
-- Name: book_copies book_copies_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.book_copies
    ADD CONSTRAINT book_copies_pkey PRIMARY KEY (id);


--
-- Name: books books_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.books
    ADD CONSTRAINT books_pkey PRIMARY KEY (id);


--
-- Name: loan_reminders loan_reminders_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loan_reminders
    ADD CONSTRAINT loan_reminders_pkey PRIMARY KEY (id);


--
-- Name: loans loans_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loans
    ADD CONSTRAINT loans_pkey PRIMARY KEY (id);


--
-- Name: readers readers_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.readers
    ADD CONSTRAINT readers_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: books_author_normalized_title; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX books_author_normalized_title ON public.books USING btree (author_id, lower(btrim(regexp_replace(title, '[[:space:]]+'::text, ' '::text, 'g'::text))));


--
-- Name: index_book_copies_on_book_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_book_copies_on_book_id ON public.book_copies USING btree (book_id);


--
-- Name: index_book_copies_on_serial_number; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_book_copies_on_serial_number ON public.book_copies USING btree (serial_number);


--
-- Name: index_loan_reminders_on_loan_id_and_kind; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_loan_reminders_on_loan_id_and_kind ON public.loan_reminders USING btree (loan_id, kind);


--
-- Name: index_loans_on_book_copy_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_loans_on_book_copy_id ON public.loans USING btree (book_copy_id);


--
-- Name: index_loans_on_due_on; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_loans_on_due_on ON public.loans USING btree (due_on) WHERE (returned_at IS NULL);


--
-- Name: index_loans_on_reader_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_loans_on_reader_id ON public.loans USING btree (reader_id);


--
-- Name: index_readers_on_card_number; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_readers_on_card_number ON public.readers USING btree (card_number);


--
-- Name: index_readers_on_lower_email; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_readers_on_lower_email ON public.readers USING btree (lower(email));


--
-- Name: one_open_loan_per_copy; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX one_open_loan_per_copy ON public.loans USING btree (book_copy_id) WHERE (returned_at IS NULL);


--
-- Name: loans fk_rails_014fbd200d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loans
    ADD CONSTRAINT fk_rails_014fbd200d FOREIGN KEY (book_copy_id) REFERENCES public.book_copies(id);


--
-- Name: loans fk_rails_1134f48ef0; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loans
    ADD CONSTRAINT fk_rails_1134f48ef0 FOREIGN KEY (reader_id) REFERENCES public.readers(id);


--
-- Name: books fk_rails_53d51ce16a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.books
    ADD CONSTRAINT fk_rails_53d51ce16a FOREIGN KEY (author_id) REFERENCES public.authors(id);


--
-- Name: book_copies fk_rails_79ba12fce3; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.book_copies
    ADD CONSTRAINT fk_rails_79ba12fce3 FOREIGN KEY (book_id) REFERENCES public.books(id);


--
-- Name: loan_reminders fk_rails_7eb472076f; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loan_reminders
    ADD CONSTRAINT fk_rails_7eb472076f FOREIGN KEY (loan_id) REFERENCES public.loans(id);


--
-- PostgreSQL database dump complete
--

SET search_path TO "$user", public;

INSERT INTO "schema_migrations" (version) VALUES
('20261214150000'),
('20261214140000'),
('20261214130000'),
('20261214120000'),
('20261214110000'),
('20261214100000'),
('20261214090000');
