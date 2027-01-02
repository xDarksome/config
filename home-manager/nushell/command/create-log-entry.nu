use ../content/content.nu
use ../log_entry.nu

use ../event_store.nu 
use ../content_store.nu
use ../view.nu 

export def main [
  --at: datetime,
  --text-file: path,
  --content-files: list<path>,
  --empty,
  --clipboard, # Attach the clipboard's image, PDF or video, or start the text from its text
  ...tags: string
]: nothing -> nothing {
  if ($tags | length) < 1 {
    error make 'At least one tag is required'
  }

  let clipboard = if $clipboard { from-clipboard } else { {text: null, content: null} }

  let file_path = if $text_file == null {
    let path = '/tmp/log-entry.md'

    rm --force $path
    touch $path

    if $clipboard.text != null {
      $clipboard.text | save --force $path
    }

    if not $empty {
      hx $path
    }

    $path 
  } else {
    $text_file
  }

  let text = open --raw $file_path

  if ($text | str trim) == '' and ($content_files | is-empty) and $clipboard.content == null {
    return
  }

  let content_files = $content_files
  | default []
  | each {|p|
    if ($p | path type) == 'dir' {
      glob ($p | path expand | path join '**' '*') --no-dir
    } else {
      [$p]
    }
  }
  | flatten

  let content = $content_files
    | each {|path| 
      let ext = ($path | path parse | get extension)
      let type = content type from-file-ext $ext
      let bytes = open --raw $path | collect | into binary
      content new $bytes $type
    }
    | append (if $clipboard.content == null { [] } else { [$clipboard.content] })

  let content_ids = $content | each {|c| $c | content id } | default []

  $content | each {|c| null | content_store store $c }

  let at = if ($at == null) {
    date now 
  } else {
    $at
  }

  let event = log_entry new $text $content_ids $tags $at

  event_store store $event

  view update {} $event
}

# The clipboard as content of a supported type (preferred) or as text.
def from-clipboard [] {
  let types = wl-paste --list-types | complete
  if $types.exit_code != 0 {
    error make 'The clipboard is empty'
  }
  let mimes = $types.stdout | lines

  let content_type = $mimes
    | each {|mime| content type try-from-mime $mime }
    | where {|type| $type != null }
    | get 0?

  if $content_type != null {
    let bytes = wl-paste --type ($content_type | content type mime) | into binary
    return {text: null, content: (content new $bytes $content_type)}
  }

  if ($mimes | any {|mime| $mime starts-with 'text/' or $mime in ['UTF8_STRING' 'STRING' 'TEXT'] }) {
    return {text: (wl-paste --no-newline), content: null}
  }

  error make $'Nothing usable on the clipboard: ($mimes | str join ", ")'
}
