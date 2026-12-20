# Проверки расширения WhoAmI

В Linux сначала импортируйте проект, затем запустите каждый сценарий. Нужен Godot 4.x; проверки выполнялись на 4.8. Отдельная папка данных не даёт тестам затронуть обычные сохранения:

```bash
export XDG_DATA_HOME="$(mktemp -d /tmp/whoami-test-data.XXXXXX)"
godot --headless --editor --import --path .
for script in tests/*_test.gd tests/expansion_smoke.gd; do
  godot --headless --path . --script "$script" || exit 1
done
```

Контрольные сценарии загружают настоящие сцены и вызывают игровые обработчики; часть вводов имитируется. Проверки не требуют Ollama, не выполняют сетевые запросы и не заменяют прохождение с экраном и реальной моделью.
