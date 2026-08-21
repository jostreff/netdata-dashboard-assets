#!/usr/bin/env bash
set -euo pipefail

# Използва текущото репо автоматично в GitHub Actions, 
# или пада до 'jostreff/netdata-dashboard-assets' при локално пускане
REPO="${GITHUB_REPOSITORY:-jostreff/netdata-dashboard-assets}"

DASHBOARD_URL="https://app.netdata.cloud/agent.tar.gz"
ARCHIVE_FILE="agent.tar.gz"

# 1. Функция за извличане на версията от отдалечения архив
get_remote_dashboard_version() {
    # Поддържа както curl, така и fetch
    if command -v fetch &>/dev/null; then
        FETCH_CMD="fetch -qo - ${DASHBOARD_URL}"
    else
        FETCH_CMD="curl -sSL ${DASHBOARD_URL}"
    fi

    $FETCH_CMD 2>/dev/null | \
        tar -tzf - 2>/dev/null | \
        grep 'allFiles\..*\.json' | \
        sed -n 's/.*allFiles\.\(.*\)\.json/\1/p' | \
        awk '{ print length, $0 }' | sort -rn | cut -d" " -f2- | head -1
}

# 2. Вземаме версията
VERSION=$(get_remote_dashboard_version)

if [ -z "$VERSION" ]; then
    echo "❌ Грешка: Не можа да се извлече версията от $DASHBOARD_URL"
    exit 1
fi

echo "🔍 Намерена версия на Dashboard: $VERSION"

# 3. Проверка дали тагът съществува в GitHub
if gh release view "$VERSION" --repo "$REPO" &>/dev/null; then
    echo "✅ Версията $VERSION вече съществува в $REPO. Няма нужда от обновяване."
    exit 0
fi

echo "🚀 Нова версия ($VERSION) бе намерена! Започва спретването на Release..."

# 4. Изтегляне на файла локално
echo "📥 Изтегляне на $DASHBOARD_URL..."
if command -v fetch &>/dev/null; then
    fetch -o "$ARCHIVE_FILE" "$DASHBOARD_URL"
else
    curl -sSL -o "$ARCHIVE_FILE" "$DASHBOARD_URL"
fi

# 5. Създаване на Release и качване на асета
echo "📤 Качване в GitHub..."
gh release create "$VERSION" "$ARCHIVE_FILE" \
    --repo "$REPO" \
    --title "Netdata Dashboard Agent $VERSION" \
    --notes "Автоматично качена версия на agent.tar.gz ($VERSION)"

echo "🎉 Успешно качена версия $VERSION!"

# Почистване
rm -f "$ARCHIVE_FILE"
