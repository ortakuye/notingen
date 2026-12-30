defmodule EAnyPanel.Blog.Report do
  use Ecto.Schema
  import Ecto.Changeset

  schema "blog_reports" do
    belongs_to :site, EAnyPanel.Blog.Site, foreign_key: :blog_site_id
    belongs_to :post, EAnyPanel.Blog.Post, foreign_key: :blog_post_id
    field :reason, :string
    field :detail, :string, default: ""
    field :status, :string, default: "open"

    timestamps(type: :utc_datetime)
  end

  def changeset(report, attrs) do
    report
    |> cast(attrs, [:blog_site_id, :blog_post_id, :reason, :detail, :status])
    |> validate_required([:blog_site_id, :reason])
    |> validate_inclusion(:reason, ~w(spam abuse copyright other))
    |> validate_length(:detail, max: 500)
    |> validate_inclusion(:status, ~w(open closed))
  end
end
