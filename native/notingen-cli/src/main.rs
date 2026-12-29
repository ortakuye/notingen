//! NOTINGEN CLI — Rust → Elixir `/api`.
//! Auth: `NOTINGEN_TOKEN`, optional `NOTINGEN_URL`.

use anyhow::{bail, Result};
use clap::{Parser, Subcommand};
use notingen_client::{Client, Config};
use serde_json::Value;
use std::io::{self, IsTerminal, Read};

#[derive(Parser, Debug)]
#[command(
    name = "notingen",
    about = "NOTINGEN terminal client (Rust → Elixir API)",
    version
)]
struct Cli {
    #[arg(
        long,
        env = "NOTINGEN_URL",
        global = true,
        default_value = "https://notingen.com"
    )]
    url: String,

    #[arg(long, env = "NOTINGEN_TOKEN", global = true)]
    token: Option<String>,

    #[command(subcommand)]
    command: Commands,
}

#[derive(Subcommand, Debug)]
enum Commands {
    /// Show URL and whether token is set
    Status,
    Note {
        #[command(subcommand)]
        action: NoteCmd,
    },
    /// Hub notes shown in Notlar
    Notes {
        #[command(subcommand)]
        action: HubNoteCmd,
    },
    /// List hashtags on hub notes
    Hashtags,
    Link {
        #[command(subcommand)]
        action: LinkCmd,
    },
    Reminders,
    /// Quick capture: URL → link, else → note
    Add {
        text: String,
        #[arg(short, long)]
        body: Option<String>,
    },
    /// SAP GUI Ctrl+Y esini: stdin or clipboard → note/link
    Yank {
        /// Read clipboard instead of stdin when stdin is a TTY
        #[arg(long)]
        clipboard: bool,
    },
}

#[derive(Subcommand, Debug)]
enum NoteCmd {
    List,
    Add {
        #[arg(short, long)]
        title: String,
        #[arg(short, long, default_value = "")]
        body: String,
        #[arg(short, long, default_value = "")]
        folder: String,
    },
}

#[derive(Subcommand, Debug)]
enum HubNoteCmd {
    List {
        #[arg(long, default_value = "")]
        q: String,
        #[arg(long, default_value = "")]
        tag: String,
    },
    Search {
        query: String,
        #[arg(long, default_value = "")]
        tag: String,
    },
    Read {
        id: String,
    },
    Add {
        #[arg(short, long)]
        title: String,
        #[arg(short, long, default_value = "")]
        body: String,
        #[arg(long, default_value = "")]
        tags: String,
    },
    Tag {
        id: String,
        tags: String,
    },
}

#[derive(Subcommand, Debug)]
enum LinkCmd {
    List,
    Add {
        url: String,
        #[arg(short, long)]
        title: Option<String>,
        #[arg(short, long)]
        note: Option<String>,
        #[arg(short, long, default_value = "")]
        folder: String,
        #[arg(long, default_value = "")]
        tags: String,
    },
}

fn main() {
    if let Err(err) = run() {
        eprintln!("error: {err:#}");
        std::process::exit(1);
    }
}

fn run() -> Result<()> {
    let cli = Cli::parse();
    let base = cli.url.trim_end_matches('/').to_string();

    match cli.command {
        Commands::Status => {
            let has = cli.token.as_deref().map(|t| !t.is_empty()).unwrap_or(false);
            println!("url={base}");
            println!(
                "token={}",
                if has {
                    "set"
                } else {
                    "missing (export NOTINGEN_TOKEN)"
                }
            );
            Ok(())
        }
        Commands::Note { action } => {
            let client = client(&base, cli.token)?;
            match action {
                NoteCmd::List => print_json(&client.list_notes()?),
                NoteCmd::Add {
                    title,
                    body,
                    folder,
                } => print_json(&client.create_note(&title, &body, &folder)?),
            }
        }
        Commands::Notes { action } => {
            let client = client(&base, cli.token)?;
            match action {
                HubNoteCmd::List { q, tag } => print_json(&client.list_hub_notes(&q, &tag)?),
                HubNoteCmd::Search { query, tag } => {
                    print_json(&client.list_hub_notes(&query, &tag)?)
                }
                HubNoteCmd::Read { id } => print_json(&client.read_hub_note(&id)?),
                HubNoteCmd::Add { title, body, tags } => {
                    print_json(&client.create_hub_note(&title, &body, &tags)?)
                }
                HubNoteCmd::Tag { id, tags } => print_json(&client.update_hub_note_tags(&id, &tags)?),
            }
        }
        Commands::Hashtags => {
            let client = client(&base, cli.token)?;
            print_json(&client.list_hashtags()?)
        }
        Commands::Link { action } => {
            let client = client(&base, cli.token)?;
            match action {
                LinkCmd::List => print_json(&client.list_links()?),
                LinkCmd::Add {
                    url,
                    title,
                    note,
                    folder,
                    tags,
                } => print_json(&client.create_link(
                    &url,
                    title.as_deref(),
                    note.as_deref(),
                    &folder,
                    &tags,
                )?),
            }
        }
        Commands::Reminders => {
            let client = client(&base, cli.token)?;
            print_json(&client.reminders()?)
        }
        Commands::Add { text, body } => {
            let client = client(&base, cli.token)?;
            match client.capture(&text, body.as_deref())? {
                notingen_client::CaptureResult::Link(v) => {
                    println!("link saved");
                    print_json(&v)
                }
                notingen_client::CaptureResult::Note(v) => {
                    println!("note saved");
                    print_json(&v)
                }
            }
        }
        Commands::Yank { clipboard } => {
            let text = read_yank_text(clipboard)?;
            let client = client(&base, cli.token)?;
            match client.capture(&text, None)? {
                notingen_client::CaptureResult::Link(v) => {
                    println!("yank → link");
                    print_json(&v)
                }
                notingen_client::CaptureResult::Note(v) => {
                    println!("yank → note");
                    print_json(&v)
                }
            }
        }
    }
}

fn client(base: &str, token: Option<String>) -> Result<Client> {
    let token = token.filter(|t| !t.trim().is_empty()).ok_or_else(|| {
        anyhow::anyhow!("NOTINGEN_TOKEN required (panel → API tokens)")
    })?;
    Client::new(Config::with(base, token)?)
}

fn read_yank_text(force_clipboard: bool) -> Result<String> {
    let mut stdin = io::stdin();
    if !force_clipboard && !stdin.is_terminal() {
        let mut buf = String::new();
        stdin.read_to_string(&mut buf)?;
        let t = buf.trim().to_string();
        if t.is_empty() {
            bail!("stdin empty");
        }
        return Ok(t);
    }
    let mut clip = arboard::Clipboard::new()?;
    let t = clip.get_text().unwrap_or_default();
    let t = t.trim().to_string();
    if t.is_empty() {
        bail!("clipboard empty (select text or copy URL, or pipe stdin)");
    }
    Ok(t)
}

fn print_json(v: &Value) -> Result<()> {
    println!("{}", serde_json::to_string_pretty(v)?);
    Ok(())
}
