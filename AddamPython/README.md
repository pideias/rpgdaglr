# Addam para a mesa de RPG

Serviço opcional de conversa local baseado no código enviado em `AddamPython.zip`. Ele usa Python 3.10+ e Ollama com `qwen2.5:0.5b`; não precisa de pacotes Python externos. O serviço escuta somente em `127.0.0.1:8091`.

```powershell
ollama pull qwen2.5:0.5b
$env:ADDAM_MODEL='qwen2.5:0.5b'
python .\AddamPython\addam_service.py
```

O app chama o Addam por meio da API .NET. Se o serviço estiver desligado, o restante da campanha continua funcionando. Esta versão gera sugestões em texto e prompts de imagem; a API anexada não tem modelo de geração de imagens.

Não exponha a porta 8091 nem a porta 11434 para a internet. Configure `Addam:ServiceUrl` somente para um endereço local confiável.
