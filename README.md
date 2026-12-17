# MeuDex

Pokédex para iPhone (iOS 17+) feita em SwiftUI, usando os dados abertos da [PokéAPI](https://pokeapi.co).

**Funções:**
- Lista com os 1025 Pokémon, busca por nome ou número e filtros por geração e tipo
- Ficha completa:
  - **Sobre:** descrição, altura, peso, gênero, captura, ovos, habilidades e fraquezas
  - **Status:** status base e EVs
  - **Evolução:** cadeia evolutiva com as condições
  - **Golpes:** por jogo e por forma de aprender
  - **Locais:** onde encontrar, por jogo
- Arte oficial, versão shiny e formas alternativas (Mega, Alola, Galar...)
- Favoritos, tabela de tipos e lista de golpes
- Cache em disco: o que você abriu uma vez funciona offline

App de fã, sem fins comerciais. Pokémon é marca da Nintendo / Game Freak / Creatures.

## Como gerar o IPA

O IPA é compilado automaticamente pelo GitHub Actions, numa máquina macOS na nuvem, a cada push na branch `main`.

1. Abra o repositório no GitHub e vá na aba **Actions**. Espere o workflow **Build IPA** ficar verde, o que leva uns 5 minutos.
2. Baixe o `MeuDex.ipa` na aba **Releases**.

## Como instalar no iPhone (pelo Windows)

1. Instale o **iTunes** (versão do site da Apple, não a da Microsoft Store) e o [Sideloadly](https://sideloadly.io).
2. Conecte o iPhone no PC pelo cabo e toque em **Confiar** no iPhone.
3. Abra o Sideloadly e arraste o `MeuDex.ipa` para ele.
4. Digite seu Apple ID e clique em **Start**.
5. No iPhone, abra **Ajustes → Privacidade e Segurança → Modo de Desenvolvedor**, ative e reinicie o aparelho.
6. Ainda no iPhone, abra **Ajustes → Geral → VPN e Gerenciamento de Dispositivo**, toque no seu Apple ID e depois em **Confiar**.

Com Apple ID gratuito o app expira em **7 dias**. Para renovar, basta repetir o passo 3 e os seus favoritos continuam salvos. Com a conta de desenvolvedor paga, a instalação dura 1 ano.
