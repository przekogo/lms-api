Reader.transaction(requires_new: true) do
  anna = Reader.create_with(full_name: "Anna Nowak", email: "anna@example.org")
               .find_or_create_by!(card_number: "000001")
  jan = Reader.create_with(full_name: "Jan Kowalski", email: "jan@example.org")
              .find_or_create_by!(card_number: "000002")
  next if Author.exists?

  lem = Author.create!(name: "Stanisław Lem")
  le_guin = Author.create!(name: "Ursula K. Le Guin")
  Book.create!(author: lem, title: "Eden")
  solaris = Book.create!(author: lem, title: "Solaris")
  earthsea = Book.create!(author: le_guin, title: "A Wizard of Earthsea")

  today = Date.current
  spare = Catalog::AddCopy.call(book: solaris, serial_number: "100001")
  Loan.create!(book_copy: spare, reader: jan, borrowed_at: (today - 40).in_time_zone,
               due_on: today - 10, returned_at: (today - 20).in_time_zone)

  [[solaris, "100002", anna, -1], [earthsea, "100003", jan, 0],
   [earthsea, "100004", anna, 3]].each do |book, serial, reader, offset|
    copy = Catalog::AddCopy.call(book: book, serial_number: serial)
    loan = Circulation::BorrowCopy.call(copy: copy, reader: reader)
    due = today + offset
    loan.update!(borrowed_at: (due - 30).in_time_zone, due_on: due)
  end
end
