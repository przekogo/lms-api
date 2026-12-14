Reader.transaction do
  Reader.create_with(full_name: "Anna Nowak", email: "anna@example.org").find_or_create_by!(card_number: "000001")
  Reader.create_with(full_name: "Jan Kowalski", email: "jan@example.org").find_or_create_by!(card_number: "000002")
end
