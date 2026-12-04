require "storytelling"

module OneFile
  class Kettle
    def call = boil

    def boil = :hot
  end

  Storytelling.tell Kettle do
    story_for :call, header: true do
      step :boil
    end
  end
end

__END__
call:
  header:
    - "Kettle: %{ending}"
  boil: "Boiled (%{took})."
