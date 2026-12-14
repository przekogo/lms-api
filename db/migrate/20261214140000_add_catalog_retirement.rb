class AddCatalogRetirement < ActiveRecord::Migration[8.1]
  def change
    add_column :books, :retired_at, :datetime
    add_column :book_copies, :retired_at, :datetime
  end
end
