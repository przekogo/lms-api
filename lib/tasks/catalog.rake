namespace :catalog do
  desc "Report books with incorrect availability counts"
  task check_availability: :environment do
    Catalog::Availability.check
  end

  desc "Recompute incorrect availability counts under each book lock"
  task reconcile_availability: :environment do
    Catalog::Availability.reconcile
  end
end
