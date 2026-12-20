defmodule EAnyPanel.NodeingenTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.Nodeingen

  test "identity is stable and public map hides private key" do
    a = Nodeingen.public_identity()
    b = Nodeingen.public_identity()
    assert a.did == b.did
    assert a.public_key == b.public_key
    refute Map.has_key?(a, :private_key)
    assert String.starts_with?(a.did, "did:notingen:")
  end

  test "sign and verify a proof immediately" do
    {:ok, proof} =
      Nodeingen.sign_event("vault_request", 42, "approved", %{
        "request_id" => 42,
        "status" => "approved"
      })

    assert {:ok, :valid} = Nodeingen.verify(proof)

    {:ok, pub} = Base.decode64(proof.public_key)
    flipped = :crypto.exor(pub, :binary.copy(<<1>>, byte_size(pub)))

    assert {:error, :invalid} =
             Nodeingen.verify(proof.payload_hash, proof.signature, Base.encode64(flipped))
  end

  test "merkle batch uses local none adapter by default" do
    {:ok, _} = Nodeingen.sign_event("test", 1, "ok", %{"n" => 1})
    assert {:ok, batch} = Nodeingen.batch_pending()
    assert batch.adapter == "none"
    assert batch.status == "local"
    assert batch.leaf_count >= 1
    assert is_binary(batch.root_hash)
  end

  test "canonical hash is key-order independent" do
    a = Nodeingen.Canonical.hash(%{"b" => 1, "a" => 2})
    b = Nodeingen.Canonical.hash(%{"a" => 2, "b" => 1})
    assert a == b
  end
end
