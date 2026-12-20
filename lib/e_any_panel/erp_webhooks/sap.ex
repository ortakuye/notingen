defmodule EAnyPanel.ErpWebhooks.Sap do
  @moduledoc """
  First-class SAP metadata for the opt-in ERP approval gate.
  Fields are business keys only; passwords and RFC secrets never belong here.
  """

  @fields ~w(bukrs belnr gjahr laufd laufi tcode vendor_code iban)

  def fields, do: @fields

  def extract(attrs) when is_map(attrs) do
    nested =
      case attrs["metadata"] || attrs[:metadata] do
        map when is_map(map) -> stringify(map)
        _ -> %{}
      end

    sap_nested =
      case nested["sap"] do
        map when is_map(map) -> stringify(map)
        _ -> %{}
      end

    Enum.reduce(@fields, %{}, fn key, acc ->
      value = first_present([attrs[key], nested[key], sap_nested[key]])

      if value do
        Map.put(acc, key, value)
      else
        acc
      end
    end)
  end

  def extract(_), do: %{}

  def present?(sap) when is_map(sap), do: map_size(sap) > 0
  def present?(_), do: false

  def default_title(sap, fallback) do
    tcode = sap["tcode"]
    bukrs = sap["bukrs"]
    laufd = sap["laufd"]
    laufi = sap["laufi"]
    belnr = sap["belnr"]

    cond do
      is_binary(fallback) and String.trim(fallback) != "" ->
        String.trim(fallback)

      tcode && laufd && laufi ->
        "SAP #{tcode} · #{bukrs || "—"} · #{laufd}/#{laufi}"

      tcode && belnr ->
        "SAP #{tcode} · #{bukrs || "—"} · #{belnr}"

      tcode ->
        "SAP #{tcode}"

      true ->
        "SAP onay"
    end
  end

  def default_ref(sap, fallback) do
    cond do
      is_binary(fallback) and String.trim(fallback) != "" ->
        String.trim(fallback)

      sap["bukrs"] && sap["belnr"] && sap["gjahr"] ->
        Enum.join([sap["bukrs"], sap["belnr"], sap["gjahr"]], "/")

      sap["laufd"] && sap["laufi"] ->
        Enum.join([sap["bukrs"] || "SAP", sap["laufd"], sap["laufi"]], "/")

      true ->
        ""
    end
  end

  def f110_preset do
    %{
      "source" => "sap",
      "title" => "SAP F110 ödeme koşusu (test)",
      "summary" => "F110 test preset. Gerçek ödeme veya SAP şifresi yok.",
      "amount" => "12500.00",
      "currency" => "TRY",
      "required_approvals" => 1,
      "bukrs" => "1000",
      "laufd" => "20261220",
      "laufi" => "TEST1",
      "tcode" => "F110",
      "vendor_code" => "V1000",
      "iban" => "TR000000000000000000000000",
      "metadata" => %{
        "sap" => %{
          "bukrs" => "1000",
          "laufd" => "20261220",
          "laufi" => "TEST1",
          "tcode" => "F110"
        }
      }
    }
  end

  def curl_example(base_url \\ "https://notingen.example") do
    """
    curl -X POST #{base_url}/api/approvals \\
      -H "Authorization: Bearer eany_TOKEN" \\
      -H "Content-Type: application/json" \\
      -d '{
        "source": "sap",
        "idempotency_key": "F110-1000-20261220-TEST1",
        "title": "SAP F110 odeme kosusu",
        "summary": "Odeme onayi",
        "amount": "12500.00",
        "currency": "TRY",
        "required_approvals": 2,
        "bukrs": "1000",
        "laufd": "20261220",
        "laufi": "TEST1",
        "tcode": "F110",
        "vendor_code": "V1000",
        "iban": "TR000000000000000000000000",
        "callback_url": "https://sap.example/notingen/callback"
      }'
    """
    |> String.trim()
  end

  def abap_example do
    """
    DATA: lo_client TYPE REF TO if_http_client,
          lv_json   TYPE string,
          lv_code   TYPE i.

    lv_json =
      '{"source":"sap","idempotency_key":"F110-1000-20261220-TEST1",' &&
      '"title":"SAP F110 odeme kosusu","amount":"12500.00","currency":"TRY",' &&
      '"required_approvals":2,"bukrs":"1000","laufd":"20261220","laufi":"TEST1",' &&
      '"tcode":"F110","vendor_code":"V1000"}'.

    cl_http_client=>create_by_url(
      EXPORTING url = 'https://notingen.example/api/approvals'
      IMPORTING client = lo_client ).

    lo_client->request->set_method( 'POST' ).
    lo_client->request->set_header_field( name = 'Content-Type' value = 'application/json' ).
    lo_client->request->set_header_field( name = 'Authorization' value = 'Bearer eany_TOKEN' ).
    lo_client->request->set_cdata( lv_json ).
    lo_client->send( ).
    lo_client->receive( ).
    lo_client->response->get_status( IMPORTING code = lv_code ).
    lo_client->close( ).
    """
    |> String.trim()
  end

  defp first_present(values) do
    Enum.find_value(values, fn
      v when is_binary(v) ->
        trimmed = String.trim(v)
        if trimmed == "", do: nil, else: trimmed

      v when is_integer(v) ->
        Integer.to_string(v)

      _ ->
        nil
    end)
  end

  defp stringify(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {to_string(k), v}
    end)
  end
end
