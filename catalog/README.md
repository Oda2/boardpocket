# Catálogo online (migrations)

Seed embutido no APK + migrations numeradas imutáveis servidas via
`https://raw.githubusercontent.com/Oda2/boardpocket/main/catalog/`.
Update é **manual** (Configurações → Catálogo); o app nunca baixa nem
aplica em background. Gerar: `make catalog-migration` (interativo:
inserir/atualizar/renomear/deletar). Publicar = mergear o PR na main.
Migration publicada nunca é editada — corrija com uma nova.
