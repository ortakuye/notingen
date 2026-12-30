defmodule EAnyPanelWeb.SpeedBudgetTest do
  use ExUnit.Case, async: true

  test "the login bundle does not statically import the note editor" do
    source = File.read!("assets/js/app.js")
    refute source =~ "import NoteEditor from"
    assert source =~ "import(\"./hooks/note_editor\")"
  end

  test "built login scripts stay under the gzip budget when assets exist" do
    app = "priv/static/assets/js/app.js"

    if File.exists?(app) do
      min = Path.join(System.tmp_dir!(), "notingen-app-budget.js")

      esbuild = Path.expand("assets/node_modules/.bin/esbuild")

      {_, 0} =
        System.cmd(esbuild, [Path.expand(app), "--minify", "--outfile=#{min}"])

      {bytes, 0} = System.cmd("gzip", ["-c", min])
      assert byte_size(bytes) < 80_000
    end
  end
end
