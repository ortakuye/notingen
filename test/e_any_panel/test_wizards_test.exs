defmodule EAnyPanel.TestWizardsTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, TestWizards}

  defp user! do
    Accounts.create_user!(%{
      email: "wiz#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "loads current wizard from priv JSON" do
    wizard = TestWizards.current_wizard()
    assert wizard
    assert wizard.version == "2026.12.31-hiz"
    assert Enum.any?(wizard.steps, &(&1.id == "hiz-liste"))
    previous_editor = TestWizards.get_wizard("2026.12.30-yazi")
    assert previous_editor.version == "2026.12.30-yazi"
    previous_marks = TestWizards.get_wizard("2026.12.30-isaret")
    assert Enum.any?(previous_marks.steps, &(&1.id == "isaret-vurgu"))
    previous_typing = TestWizards.get_wizard("2026.12.30-yazi")
    assert Enum.any?(previous_typing.steps, &(&1.id == "yazi-ses"))
    previous_publish = TestWizards.get_wizard("2026.12.30-yayin")
    assert previous_publish.version == "2026.12.30-yayin"
    assert Enum.any?(previous_publish.steps, &(&1.id == "yayin-taslak"))
    previous_writing = TestWizards.get_wizard("2026.12.30-yazma")
    assert previous_writing.version == "2026.12.30-yazma"
    assert Enum.any?(previous_writing.steps, &(&1.id == "yazma-ac"))
    previous_sources = TestWizards.get_wizard("2026.12.30-kaynaklar")
    assert Enum.any?(previous_sources.steps, &(&1.id == "kaynak-ac"))
    previous_blog = TestWizards.get_wizard("2026.12.30-blog")
    assert previous_blog.version == "2026.12.30-blog"
    assert length(wizard.steps) >= 3
    assert Enum.any?(previous_blog.steps, &(&1.id == "blog-ac"))
    assert Enum.any?(previous_blog.steps, &(&1.id == "blog-yayinla"))
    assert Enum.any?(previous_blog.steps, &(&1.id == "blog-medya"))
    assert Enum.any?(previous_blog.steps, &(&1.id == "blog-kaldir"))
    assert Enum.any?(previous_blog.steps, &(&1.id == "blog-foto"))
    assert Enum.any?(previous_blog.steps, &(&1.id == "blog-ekran"))
    previous_notes = TestWizards.get_wizard("2026.12.30-not-md-kota")
    assert Enum.any?(previous_notes.steps, &(&1.id == "not-ac-duzenle"))
    assert Enum.any?(previous_notes.steps, &(&1.id == "fitness-durur"))
    previous_fitness_visuals = TestWizards.get_wizard("2026.12.30-fitness-gorsel-video")
    assert Enum.any?(previous_fitness_visuals.steps, &(&1.id == "fitness-unite-kapaklari"))
    assert Enum.any?(previous_fitness_visuals.steps, &(&1.id == "fitness-sinav-video"))
    assert Enum.any?(previous_fitness_visuals.steps, &(&1.id == "futbol-gorsel-durur"))
    previous_aktif = TestWizards.get_wizard("2026.12.26-aktif-moduller-ana-menu")
    assert Enum.any?(previous_aktif.steps, &(&1.id == "modul-ac-ana-menu"))
    assert Enum.any?(previous_aktif.steps, &(&1.id == "futbol-tek-dokunus"))
    assert Enum.any?(previous_aktif.steps, &(&1.id == "modul-kapat-menu-temiz"))
    sap_save = TestWizards.get_wizard("2026.12.22-sap-access-save")
    assert Enum.any?(sap_save.steps, &(&1.id == "sap-sablon-ac"))
    assert Enum.any?(sap_save.steps, &(&1.id == "not-listeden-ac"))
    assert Enum.any?(sap_save.steps, &(&1.id == "yeni-not-govde"))
    md_mirror = TestWizards.get_wizard("2026.12.29-md-mirror")
    assert Enum.any?(md_mirror.steps, &(&1.id == "md-menu"))
    assert Enum.any?(md_mirror.steps, &(&1.id == "md-ajan-klasor"))
    assert Enum.any?(md_mirror.steps, &(&1.id == "md-sunucu"))
    previous_beslenme = TestWizards.get_wizard("2026.12.26-futbol-beslenme")
    assert Enum.any?(previous_beslenme.steps, &(&1.id == "beslenme-ac"))
    assert Enum.any?(previous_beslenme.steps, &(&1.id == "beslenme-kartlar"))
    assert Enum.any?(previous_beslenme.steps, &(&1.id == "gunluk-kontrol"))
    previous_deploy = TestWizards.get_wizard("2026.12.26-deploy-onay-kapisi")
    assert Enum.any?(previous_deploy.steps, &(&1.id == "kuru-istek"))
    assert Enum.any?(previous_deploy.steps, &(&1.id == "telefonda-onayla"))
    assert Enum.any?(previous_deploy.steps, &(&1.id == "notlar-sade-deploy"))
    previous_coach = TestWizards.get_wizard("2026.12.26-futbol-antrenor-odev")
    assert Enum.any?(previous_coach.steps, &(&1.id == "antrenor-ac"))
    assert Enum.any?(previous_coach.steps, &(&1.id == "toplu-odev"))
    assert Enum.any?(previous_coach.steps, &(&1.id == "durum-isaretle"))
    previous_video = TestWizards.get_wizard("2026.12.26-futbol-video-onay")
    assert Enum.any?(previous_video.steps, &(&1.id == "hareket-gonder"))
    assert Enum.any?(previous_video.steps, &(&1.id == "rol-ve-onay"))
    assert Enum.any?(previous_video.steps, &(&1.id == "ai-iste"))
    previous_fitness = TestWizards.get_wizard("2026.12.26-fitness-1-tekrar")
    assert Enum.any?(previous_fitness.steps, &(&1.id == "fitness-sec"))
    assert Enum.any?(previous_fitness.steps, &(&1.id == "evde-1-tekrar"))
    assert Enum.any?(previous_fitness.steps, &(&1.id == "zorlandim-fitness"))
    previous_idol = TestWizards.get_wizard("2026.12.26-futbol-idol-yollari")
    assert Enum.any?(previous_idol.steps, &(&1.id == "idol-yolu-sec"))
    assert Enum.any?(previous_idol.steps, &(&1.id == "zorlandim-hatirlat"))
    assert Enum.any?(previous_idol.steps, &(&1.id == "yaptim-yildiz"))
    previous_visuals = TestWizards.get_wizard("2026.12.25-futbol-demo-gorseller")
    assert Enum.any?(previous_visuals.steps, &(&1.id == "futbol-demo-gorseller"))
    assert Enum.any?(previous_visuals.steps, &(&1.id == "futbol-trivela-video"))
    previous_futbol = TestWizards.get_wizard("2026.12.25-gelisim-yolu-futbol")
    assert Enum.any?(previous_futbol.steps, &(&1.id == "yol"))
    assert Enum.any?(previous_futbol.steps, &(&1.id == "modul-ac"))
    previous_bots = TestWizards.get_wizard("2026.12.25-bots-mcp-cli")
    assert Enum.any?(previous_bots.steps, &(&1.id == "botlar-sayfa"))
    assert Enum.any?(previous_bots.steps, &(&1.id == "skill-indir"))
    previous_isolation = TestWizards.get_wizard("2026.12.25-self-host-isolation")
    assert Enum.any?(previous_isolation.steps, &(&1.id == "dugum-kipi"))
    assert Enum.any?(previous_isolation.steps, &(&1.id == "kurulum-metni"))
    previous_akis = TestWizards.get_wizard("2026.12.25-akis-pin")
    assert Enum.any?(previous_akis.steps, &(&1.id == "link-pinle"))
    assert Enum.any?(previous_akis.steps, &(&1.id == "fikir-yayinla"))
    quotas = TestWizards.get_wizard("2026.12.23-uyelik-kotalari")
    assert Enum.any?(quotas.steps, &(&1.id == "kotalar-sayfa"))
    assert Enum.any?(quotas.steps, &(&1.id == "kotalar-elle-kaydet"))
    previous_guest = TestWizards.get_wizard("2026.12.22-guest-names-admin-lock")
    assert Enum.any?(previous_guest.steps, &(&1.id == "profil-gorunen-ad"))
    assert Enum.any?(previous_guest.steps, &(&1.id == "yonetim-uye-admin"))
    previous_nodeingen = TestWizards.get_wizard("2026.12.20-nodeingen-modular")
    assert Enum.any?(previous_nodeingen.steps, &(&1.id == "temel-sade"))
    assert Enum.any?(previous_nodeingen.steps, &(&1.id == "kanit-dogrula"))
    previous = TestWizards.get_wizard("2026.12.20-multi-approval-mobile")
    assert Enum.any?(previous.steps, &(&1.id == "onay-kart-thread"))
    assert Enum.any?(previous.steps, &(&1.id == "cikis-mobil"))
    ui = TestWizards.get_wizard("2026.12.20-ui-cleanup")
    assert Enum.any?(ui.steps, &(&1.id == "sifre-liste"))
    assert Enum.any?(TestWizards.list_wizards(), &(&1.version == "2026.12.18-note-core-audit"))
    note_core = TestWizards.get_wizard("2026.12.18-note-core-audit")
    assert Enum.any?(note_core.steps, &(&1.id == "domains-cip"))
    assert Enum.any?(TestWizards.list_wizards(), &(&1.version == "2026.12.18-domainler"))
    assert Enum.any?(TestWizards.list_wizards(), &(&1.version == "2026.12.18-sunucular"))
    assert Enum.any?(TestWizards.list_wizards(), &(&1.version == "2026.12.18-intuitive-loop"))
    assert Enum.any?(TestWizards.list_wizards(), &(&1.version == "2026.12.17-tauri-cli"))
    assert Enum.any?(TestWizards.list_wizards(), &(&1.version == "2026.12.16-notingen-demo"))
    assert Enum.any?(TestWizards.list_wizards(), &(&1.version == "2026.12.16-nav-usability"))

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.20-multi-approval-mobile")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.20-nodeingen-modular")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.29-md-mirror")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.22-sap-access-save")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.25-bots-mcp-cli")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.25-gelisim-yolu-futbol")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.25-futbol-demo-gorseller")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.25-self-host-isolation")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.25-akis-pin")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.26-futbol-idol-yollari")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.26-fitness-1-tekrar")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.26-deploy-onay-kapisi")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.26-futbol-beslenme")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.26-futbol-antrenor-odev")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.26-futbol-video-onay")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.26-aktif-moduller-ana-menu")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.29-md-mirror")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.30-fitness-gorsel-video")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.30-not-md-kota")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.30-blog")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.30-kaynaklar")
           )

    assert Enum.any?(
             TestWizards.list_wizards(),
             &(&1.version == "2026.12.23-uyelik-kotalari")
           )
  end

  test "saves pass/fail progress per user" do
    user = user!()
    wizard = TestWizards.current_wizard()
    step = List.first(wizard.steps)

    progress0 = TestWizards.progress(user.id, wizard)
    assert progress0.answered == 0
    refute progress0.complete?

    TestWizards.save_result!(user.id, wizard.version, step.id, "pass", "")
    progress1 = TestWizards.progress(user.id, wizard)
    assert progress1.answered == 1

    TestWizards.save_result!(user.id, wizard.version, step.id, "fail", "toolbar yok")
    [fail] = TestWizards.failed_results(user.id, wizard.version)
    assert fail.step_id == step.id
    assert fail.note == "toolbar yok"
  end
end
