# Note marks and drawing

Owner marks stay in the note Markdown. Public pages, excerpts, RSS, share previews, terminal text, shared `/p` links and blog export drop private margin notes and drawing source.

## Storage

- Highlight: `==text=={sari}` with `sari`, `yesil`, `mavi` or `pembe`. Bare `==text==` means `sari`.
- Underline: `++text++` is straight. `++~text~++` is the hand style. Neither is a link.
- Margin note: `[[kenar:ID]]marked text[[/kenar]]`. The private note text lives in a trailing block:

```
:::notingen-kenar
ID	note text
:::
```

If the marked text is deleted, the block stays and the editor labels it `Bağlı olduğu yer silindi`.

- Drawing: a fenced `notingen-cizim` block of stroke JSON. Ink is not searchable text.

Elsewhere these marks show as plain text. That is the degradation.

## Pen

`Kalem: Yaz` leaves pen input to the system, including handwriting-to-text. `Kalem: Çiz` turns pen input into ink. The choice is stored on the device. Ink is not anchored to a paragraph, because reflow would move the words out from under the stroke.
