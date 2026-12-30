defmodule EAnyPanel.BlogTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Blog, Hub}
  alias EAnyPanel.Blog.Handle

  defp user(email) do
    Accounts.create_user!(%{email: email, password: "Testing123!", role: "admin"})
  end

  defp note(user, attrs) do
    {:ok, note} =
      Hub.save(
        user.id,
        nil,
        Map.merge(
          %{"kind" => "note", "title" => "Merhaba", "body" => "Gizli taslak", "status" => "open"},
          attrs
        )
      )

    note
  end

  test "normalizes Turkish handles and rejects reserved names" do
    assert Handle.normalize("İlker Kaan") == "ilker-kaan"
    assert Handle.normalize("Çağrı") == "cagri"
    assert {:error, :reserved_handle} = Handle.validate("admin")
    assert {:error, :reserved_handle} = Handle.validate("login")
    assert {:error, :reserved_handle} = Handle.validate("api")
    assert {:ok, "atolye"} = Handle.validate("Atölye")
  end

  test "publish snapshots the note and later autosave stays private" do
    owner = user("blog-owner-#{System.unique_integer([:positive])}@test.local")
    {:ok, _} = Blog.activate(owner, "atolye-#{owner.id}")
    note = note(owner, %{})

    assert {:ok, post} = Blog.publish(owner, note.id)
    assert post.body_text == "Gizli taslak"
    site = Blog.get_site_for_user(owner.id)
    assert Blog.get_public_post(site, post.slug).body_text == "Gizli taslak"

    {:ok, _} = Hub.save(owner.id, note.id, %{"body" => "yarim cumle", "expected_rev" => note.rev})
    published = Blog.get_public_post(site, post.slug)
    assert published.body_text == "Gizli taslak"
    refute published.body_text =~ "yarim"

    assert {:ok, updated} = Blog.publish(owner, note.id)
    assert updated.body_text == "yarim cumle"
  end

  test "only the owner can publish and unpublish hides the post" do
    owner = user("blog-own-#{System.unique_integer([:positive])}@test.local")
    other = user("blog-other-#{System.unique_integer([:positive])}@test.local")
    {:ok, _} = Blog.activate(owner, "sahip-#{owner.id}")
    note = note(owner, %{"title" => "Benim"})

    assert {:error, :not_found} = Blog.publish(other, note.id)
    assert {:ok, post} = Blog.publish(owner, note.id)
    assert {:ok, _} = Blog.unpublish(owner, note.id)
    site = Blog.get_site_for_user(owner.id)
    assert Blog.get_public_post(site, post.slug) == nil
  end

  test "held handles cannot be claimed from the app" do
    Application.put_env(:e_any_panel, :blog_held_handles, ["tutulan"])
    owner = user("blog-hold-#{System.unique_integer([:positive])}@test.local")
    assert {:error, :reserved_handle} = Blog.activate(owner, "tutulan")
    assert {:ok, site} = Blog.assign_held_handle(owner.id, "tutulan")
    assert site.handle == "tutulan"
  after
    Application.put_env(:e_any_panel, :blog_held_handles, [])
  end

  test "photo upload strips jpeg metadata and stays private until publish" do
    owner = user("blog-media-#{System.unique_integer([:positive])}@test.local")
    {:ok, _} = Blog.activate(owner, "medya-#{owner.id}")
    note = note(owner, %{"title" => "Foto", "body" => ""})
    jpeg = jpeg_with_exif()

    assert {:ok, media} =
             Blog.Media.store(owner.id, note.id, "cek.jpg", jpeg, content_type: "image/jpeg")

    {:ok, path, _} = Blog.Media.public_bytes(media)
    stored = File.read!(path)
    refute stored =~ "GPS"
    assert {:error, :not_found} = Blog.public_media(media.token)

    assert {:ok, post} = Blog.publish(owner, note.id)
    assert post.layout == "photo"
    assert {:ok, _, "image/jpeg"} = Blog.public_media(media.token)

    assert {:ok, _} = Blog.unpublish(owner, note.id)
    assert {:error, :not_found} = Blog.public_media(media.token)
  end

  test "profile photo is public only while the blog is active" do
    owner = user("blog-avatar-#{System.unique_integer([:positive])}@test.local")
    {:ok, site} = Blog.activate(owner, "portre-#{owner.id}")
    jpeg = jpeg_with_exif()
    assert {:ok, updated} = Blog.set_avatar(owner, "ben.jpg", jpeg, "image/jpeg")
    assert {:ok, _path, "image/jpeg"} = Blog.public_media(updated.avatar_token)
    {:ok, _} = Blog.suspend_site(owner, site.id)
    assert {:error, :not_found} = Blog.public_media(updated.avatar_token)
  end

  test "custom domain must be verified and cannot be a platform host" do
    owner = user("blog-dom-#{System.unique_integer([:positive])}@test.local")
    {:ok, site} = Blog.activate(owner, "dukkan-#{owner.id}")
    assert {:error, :platform_domain} = Blog.set_custom_domain(owner, "notingen.com")
    assert {:ok, pending} = Blog.set_custom_domain(owner, "dukkan.example")
    assert pending.domain_status == "pending"
    assert Blog.get_site_by_domain("dukkan.example") == nil

    token = pending.domain_token

    Application.put_env(:e_any_panel, :blog_dns_lookup, fn
      "_notingen-blog.dukkan.example", :txt -> ["notingen-blog-verify=#{token}"]
      _, :cname -> ["#{site.handle}.notingen.com"]
      _, _ -> []
    end)

    {{:ok, verified}, info} = Blog.check_custom_domain(owner)
    assert info.txt_ok
    assert verified.domain_verified_at
    assert Blog.get_site_by_domain("dukkan.example").id == site.id
  after
    Application.delete_env(:e_any_panel, :blog_dns_lookup)
  end

  defp jpeg_with_exif do
    # Minimal JPEG with an APP1 segment that contains a GPS marker string.
    exif = "Exif\0\0GPSLatitude"
    len = byte_size(exif) + 2
    <<0xFF, 0xD8, 0xFF, 0xE1, len::16, exif::binary, 0xFF, 0xD9>>
  end
end
