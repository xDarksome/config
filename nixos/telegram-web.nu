# tg:// handler: opens the link in Telegram Web, which takes any tg:// link
# in its tgaddr parameter (e.g. tg://resolve?domain=name, tg://join?invite=…).

def main [url: string] {
  ^xdg-open $"https://web.telegram.org/k/#?tgaddr=($url | url encode --all)"
}
