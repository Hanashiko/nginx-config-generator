#!/bin/bash

# ============================================
# Nginx Config Generator v2
# Генератор конфігурацій для Nginx
# ============================================

set -e

# Кольори для виводу
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color

# Директорія для збереження конфігів
OUTPUT_DIR="${OUTPUT_DIR:-./nginx-configs}"

# ============================================
# Допоміжні функції
# ============================================

print_header() {
    echo -e "\n${CYAN}╔════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║${NC}   ${GREEN}🔧 Nginx Config Generator v2.0 🔧${NC}        ${CYAN}║${NC}"
    echo -e "${CYAN}╚════════════════════════════════════════════╝${NC}\n"
}

print_menu() {
    echo -e "${YELLOW}Оберіть тип конфігурації:${NC}\n"
    echo -e "  ${GREEN}1)${NC} Статичний сайт (HTML/CSS/JS)"
    echo -e "  ${GREEN}2)${NC} Reverse Proxy (проксі на бекенд)"
    echo -e "  ${GREEN}3)${NC} PHP-FPM сайт (Laravel, WordPress тощо)"
    echo -e "  ${GREEN}4)${NC} Node.js додаток"
    echo -e "  ${GREEN}5)${NC} Load Balancer (балансувальник)"
    echo -e "  ${GREEN}6)${NC} WebSocket проксі"
    echo -e "  ${GREEN}7)${NC} SPA (Single Page Application)"
    echo -e "  ${GREEN}0)${NC} Вихід"
    echo ""
}

read_input() {
    local prompt="$1"
    local default="$2"
    local result
    
    if [ -n "$default" ]; then
        echo -ne "${BLUE}$prompt${NC} [${GREEN}$default${NC}]: " >&2
    else
        echo -ne "${BLUE}$prompt${NC}: " >&2
    fi
    
    read result
    echo "${result:-$default}"
}

confirm() {
    local prompt="$1"
    local response
    echo -ne "${YELLOW}$prompt${NC} [y/N]: " >&2
    read response
    [[ "$response" =~ ^[Yy]$ ]]
}

create_output_dir() {
    mkdir -p "$OUTPUT_DIR"
}

save_config() {
    local filename="$1"
    local content="$2"
    local filepath="$OUTPUT_DIR/$filename"
    
    echo "$content" > "$filepath"
    echo -e "\n${GREEN}✓ Конфіг збережено:${NC} $filepath"
}

# ============================================
# Спільні опції (SSL, редіректи, gzip, кеш)
# ============================================

ask_common_options() {
    local domain="$1"
    
    echo -e "\n${MAGENTA}━━━ Опції ━━━${NC}\n"
    
    # SSL
    if confirm "Додати SSL (Let's Encrypt)?"; then
        ENABLE_SSL=true
    else
        ENABLE_SSL=false
    fi
    
    # Редіректи
    if $ENABLE_SSL; then
        if confirm "Редірект HTTP → HTTPS?"; then
            REDIRECT_HTTP=true
        else
            REDIRECT_HTTP=false
        fi
    else
        REDIRECT_HTTP=false
    fi
    
    echo -e "\n${YELLOW}Редірект www:${NC}"
    echo "  0) Без редіректу"
    echo "  1) www → non-www (example.com)"
    echo "  2) non-www → www (www.example.com)"
    WWW_REDIRECT=$(read_input "Оберіть" "0")
    
    # Gzip
    if confirm "Увімкнути gzip стиснення?"; then
        ENABLE_GZIP=true
    else
        ENABLE_GZIP=false
    fi
    
    # Кешування
    if confirm "Увімкнути кешування статики?"; then
        ENABLE_CACHE=true
        CACHE_DAYS=$(read_input "Термін кешування (днів)" "30")
    else
        ENABLE_CACHE=false
    fi
}

# Генерація SSL блоку (без listen - він додається окремо)
generate_ssl_block() {
    local domain="$1"
    
    if $ENABLE_SSL; then
        cat << EOF
    ssl_certificate /etc/letsencrypt/live/$domain/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/$domain/privkey.pem;
    ssl_session_timeout 1d;
    ssl_session_cache shared:SSL:50m;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384;
    ssl_prefer_server_ciphers off;
    
    # HSTS
    add_header Strict-Transport-Security "max-age=63072000" always;
EOF
    fi
}

# Генерація gzip блоку
generate_gzip_block() {
    if $ENABLE_GZIP; then
        cat << 'EOF'
    
    # Gzip стиснення
    gzip on;
    gzip_vary on;
    gzip_min_length 1024;
    gzip_proxied any;
    gzip_comp_level 6;
    gzip_types
        text/plain
        text/css
        text/xml
        text/javascript
        application/javascript
        application/json
        application/xml
        application/xml+rss
        application/xhtml+xml
        font/woff
        font/woff2
        image/svg+xml;
EOF
    fi
}

# Генерація блоку кешування
generate_cache_block() {
    if $ENABLE_CACHE; then
        cat << EOF
    
    # Кешування статичних файлів
    location ~* \.(jpg|jpeg|png|gif|ico|webp|avif)$ {
        expires ${CACHE_DAYS}d;
        add_header Cache-Control "public, immutable";
        access_log off;
    }
    
    location ~* \.(css|js)$ {
        expires ${CACHE_DAYS}d;
        add_header Cache-Control "public";
        access_log off;
    }
    
    location ~* \.(woff|woff2|ttf|otf|eot|svg)$ {
        expires ${CACHE_DAYS}d;
        add_header Cache-Control "public, immutable";
        access_log off;
    }
EOF
    fi
}

# Генерація www редіректу (окремий server блок)
generate_www_redirect_block() {
    local domain="$1"
    local ssl_listen=""
    local ssl_certs=""
    
    if $ENABLE_SSL; then
        ssl_listen="listen 443 ssl http2;"
        ssl_certs="
    ssl_certificate /etc/letsencrypt/live/$domain/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/$domain/privkey.pem;"
    fi
    
    case $WWW_REDIRECT in
        1) # www → non-www
            cat << EOF

# Редірект www → non-www
server {
    listen 80;
    $ssl_listen
    server_name www.$domain;
    $ssl_certs
    return 301 \$scheme://$domain\$request_uri;
}
EOF
            ;;
        2) # non-www → www
            cat << EOF

# Редірект non-www → www
server {
    listen 80;
    $ssl_listen
    server_name $domain;
    $ssl_certs
    return 301 \$scheme://www.$domain\$request_uri;
}
EOF
            ;;
    esac
}

# Генерація HTTP → HTTPS редіректу
generate_http_redirect() {
    local domain="$1"
    local server_names="$domain"
    
    # Визначаємо server_name залежно від www редіректу
    case $WWW_REDIRECT in
        1) server_names="$domain" ;;      # www редіректиться окремо
        2) server_names="www.$domain" ;;  # non-www редіректиться окремо
        *) server_names="$domain www.$domain" ;;
    esac
    
    if $ENABLE_SSL && $REDIRECT_HTTP; then
        cat << EOF

# Редірект HTTP → HTTPS
server {
    listen 80;
    server_name $server_names;
    return 301 https://\$host\$request_uri;
}
EOF
    fi
}

# Визначення server_name для основного блоку
get_server_name() {
    local domain="$1"
    
    case $WWW_REDIRECT in
        1) echo "$domain" ;;              # www редіректиться, слухаємо тільки non-www
        2) echo "www.$domain" ;;          # non-www редіректиться, слухаємо тільки www
        *) echo "$domain www.$domain" ;;  # слухаємо обидва
    esac
}

# Визначення listen директив
get_listen_directives() {
    if $ENABLE_SSL && $REDIRECT_HTTP; then
        echo "listen 443 ssl http2;"
    elif $ENABLE_SSL; then
        echo "listen 80;
    listen 443 ssl http2;"
    else
        echo "listen 80;"
    fi
}

# ============================================
# Шаблони конфігурацій
# ============================================

# 1. Статичний сайт
generate_static_site() {
    echo -e "\n${CYAN}━━━ Статичний сайт ━━━${NC}\n"
    
    local domain=$(read_input "Домен" "example.com")
    local root_path=$(read_input "Шлях до файлів" "/var/www/$domain/public")
    
    ask_common_options "$domain"
    
    local server_name=$(get_server_name "$domain")
    local listen=$(get_listen_directives)
    
    local config="# Конфігурація для статичного сайту: $domain
# Згенеровано: $(date)
$(generate_http_redirect "$domain")
$(generate_www_redirect_block "$domain")

server {
    $listen
    $(generate_ssl_block "$domain")
    
    server_name $server_name;
    root $root_path;
    index index.html index.htm;
    
    # Логи
    access_log /var/log/nginx/${domain}_access.log;
    error_log /var/log/nginx/${domain}_error.log;
    $(generate_gzip_block)
    $(generate_cache_block)
    
    # Основний location
    location / {
        try_files \$uri \$uri/ =404;
    }
    
    # Заборона доступу до прихованих файлів
    location ~ /\\. {
        deny all;
    }
}"

    save_config "${domain}.conf" "$config"
}

# 2. Reverse Proxy
generate_reverse_proxy() {
    echo -e "\n${CYAN}━━━ Reverse Proxy ━━━${NC}\n"
    
    local domain=$(read_input "Домен" "api.example.com")
    local backend_host=$(read_input "Backend хост" "localhost")
    local backend_port=$(read_input "Backend порт" "3000")
    
    local enable_websocket=false
    if confirm "Підтримка WebSocket?"; then
        enable_websocket=true
    fi
    
    ask_common_options "$domain"
    
    local server_name=$(get_server_name "$domain")
    local listen=$(get_listen_directives)
    
    local websocket_config=""
    if $enable_websocket; then
        websocket_config="
        # WebSocket підтримка
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection \"upgrade\";"
    fi
    
    local config="# Reverse Proxy для: $domain → $backend_host:$backend_port
# Згенеровано: $(date)
$(generate_http_redirect "$domain")
$(generate_www_redirect_block "$domain")

upstream ${domain//./_}_backend {
    server $backend_host:$backend_port;
    keepalive 32;
}

server {
    $listen
    $(generate_ssl_block "$domain")
    
    server_name $server_name;
    
    # Логи
    access_log /var/log/nginx/${domain}_access.log;
    error_log /var/log/nginx/${domain}_error.log;
    
    # Ліміти
    client_max_body_size 100M;
    proxy_connect_timeout 60s;
    proxy_send_timeout 60s;
    proxy_read_timeout 60s;
    $(generate_gzip_block)
    
    location / {
        proxy_pass http://${domain//./_}_backend;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        $websocket_config
    }
}"

    save_config "${domain}.conf" "$config"
}

# 3. PHP-FPM
generate_php_fpm() {
    echo -e "\n${CYAN}━━━ PHP-FPM сайт ━━━${NC}\n"
    
    local domain=$(read_input "Домен" "site.example.com")
    local root_path=$(read_input "Шлях до файлів" "/var/www/$domain/public")
    local php_socket=$(read_input "PHP-FPM сокет" "unix:/var/run/php/php8.2-fpm.sock")
    
    local is_laravel=false
    if confirm "Це Laravel/Symfony проект?"; then
        is_laravel=true
    fi
    
    ask_common_options "$domain"
    
    local server_name=$(get_server_name "$domain")
    local listen=$(get_listen_directives)
    
    local try_files="\$uri \$uri/ =404"
    if $is_laravel; then
        try_files="\$uri \$uri/ /index.php?\$query_string"
    fi
    
    local config="# PHP-FPM конфігурація для: $domain
# Згенеровано: $(date)
$(generate_http_redirect "$domain")
$(generate_www_redirect_block "$domain")

server {
    $listen
    $(generate_ssl_block "$domain")
    
    server_name $server_name;
    root $root_path;
    index index.php index.html;
    
    # Логи
    access_log /var/log/nginx/${domain}_access.log;
    error_log /var/log/nginx/${domain}_error.log;
    
    # Ліміт завантажень
    client_max_body_size 64M;
    $(generate_gzip_block)
    $(generate_cache_block)
    
    location / {
        try_files $try_files;
    }
    
    # PHP обробка
    location ~ \\.php\$ {
        fastcgi_pass $php_socket;
        fastcgi_index index.php;
        fastcgi_param SCRIPT_FILENAME \$realpath_root\$fastcgi_script_name;
        include fastcgi_params;
        
        fastcgi_buffer_size 128k;
        fastcgi_buffers 4 256k;
        fastcgi_busy_buffers_size 256k;
    }
    
    # Заборона доступу до прихованих файлів
    location ~ /\\. {
        deny all;
    }
    
    # Заборона доступу до чутливих файлів
    location ~* /(composer\\.(json|lock)|package\\.json|\\.env|artisan)\$ {
        deny all;
    }
}"

    save_config "${domain}.conf" "$config"
}

# 4. Node.js
generate_nodejs() {
    echo -e "\n${CYAN}━━━ Node.js додаток ━━━${NC}\n"
    
    local domain=$(read_input "Домен" "app.example.com")
    local node_port=$(read_input "Node.js порт" "3000")
    local static_path=$(read_input "Шлях до статики (або '-' щоб пропустити)" "-")
    
    ask_common_options "$domain"
    
    local server_name=$(get_server_name "$domain")
    local listen=$(get_listen_directives)
    
    local static_location=""
    if [ "$static_path" != "-" ]; then
        static_location="
    # Статичні файли
    location /static/ {
        alias $static_path/;
        expires 30d;
        add_header Cache-Control \"public\";
    }"
    fi
    
    local config="# Node.js конфігурація для: $domain
# Згенеровано: $(date)
$(generate_http_redirect "$domain")
$(generate_www_redirect_block "$domain")

upstream ${domain//./_}_node {
    server 127.0.0.1:$node_port;
    keepalive 64;
}

server {
    $listen
    $(generate_ssl_block "$domain")
    
    server_name $server_name;
    
    # Логи
    access_log /var/log/nginx/${domain}_access.log;
    error_log /var/log/nginx/${domain}_error.log;
    $(generate_gzip_block)
    $static_location
    
    location / {
        proxy_pass http://${domain//./_}_node;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
        
        # Таймаути
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
    }
}"

    save_config "${domain}.conf" "$config"
}

# 5. Load Balancer
generate_load_balancer() {
    echo -e "\n${CYAN}━━━ Load Balancer ━━━${NC}\n"
    
    local domain=$(read_input "Домен" "lb.example.com")
    local num_backends=$(read_input "Кількість бекендів" "3")
    
    echo -e "\n${YELLOW}Алгоритм балансування:${NC}"
    echo "  1) Round Robin (по черзі)"
    echo "  2) Least Connections (найменше з'єднань)"
    echo "  3) IP Hash (прив'язка по IP)"
    local algo_choice=$(read_input "Оберіть" "1")
    
    local backends=""
    for ((i=1; i<=num_backends; i++)); do
        local backend=$(read_input "Backend $i (host:port)" "backend$i.local:8080")
        local weight=$(read_input "  Вага (1-10)" "1")
        backends="$backends    server $backend weight=$weight;\n"
    done
    
    ask_common_options "$domain"
    
    local algo_directive=""
    case $algo_choice in
        2) algo_directive="    least_conn;" ;;
        3) algo_directive="    ip_hash;" ;;
    esac
    
    local server_name=$(get_server_name "$domain")
    local listen=$(get_listen_directives)
    
    local config="# Load Balancer для: $domain
# Згенеровано: $(date)
$(generate_http_redirect "$domain")
$(generate_www_redirect_block "$domain")

upstream ${domain//./_}_cluster {
$algo_directive
$(echo -e "$backends")
    keepalive 32;
}

server {
    $listen
    $(generate_ssl_block "$domain")
    
    server_name $server_name;
    
    # Логи
    access_log /var/log/nginx/${domain}_access.log;
    error_log /var/log/nginx/${domain}_error.log;
    $(generate_gzip_block)
    
    location / {
        proxy_pass http://${domain//./_}_cluster;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        
        # Failover
        proxy_next_upstream error timeout invalid_header http_500 http_502 http_503;
        proxy_connect_timeout 5s;
    }
    
    # Health check endpoint
    location /health {
        access_log off;
        return 200 'OK';
        add_header Content-Type text/plain;
    }
}"

    save_config "${domain}.conf" "$config"
}

# 6. WebSocket Proxy
generate_websocket() {
    echo -e "\n${CYAN}━━━ WebSocket Proxy ━━━${NC}\n"
    
    local domain=$(read_input "Домен" "ws.example.com")
    local ws_port=$(read_input "WebSocket порт" "8080")
    local ws_path=$(read_input "WebSocket шлях" "/ws")
    
    ask_common_options "$domain"
    
    local server_name=$(get_server_name "$domain")
    local listen=$(get_listen_directives)
    
    local config="# WebSocket Proxy для: $domain
# Згенеровано: $(date)
$(generate_http_redirect "$domain")
$(generate_www_redirect_block "$domain")

map \$http_upgrade \$connection_upgrade {
    default upgrade;
    '' close;
}

upstream ${domain//./_}_websocket {
    server 127.0.0.1:$ws_port;
    keepalive 32;
}

server {
    $listen
    $(generate_ssl_block "$domain")
    
    server_name $server_name;
    
    # Логи
    access_log /var/log/nginx/${domain}_access.log;
    error_log /var/log/nginx/${domain}_error.log;
    $(generate_gzip_block)
    
    # WebSocket endpoint
    location $ws_path {
        proxy_pass http://${domain//./_}_websocket;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection \$connection_upgrade;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        
        # Таймаути для довгих з'єднань
        proxy_read_timeout 3600s;
        proxy_send_timeout 3600s;
    }
    
    # Звичайні HTTP запити
    location / {
        proxy_pass http://${domain//./_}_websocket;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }
}"

    save_config "${domain}.conf" "$config"
}

# 7. SPA (Single Page Application)
generate_spa() {
    echo -e "\n${CYAN}━━━ SPA (React/Vue/Angular) ━━━${NC}\n"
    
    local domain=$(read_input "Домен" "app.example.com")
    local root_path=$(read_input "Шлях до build" "/var/www/$domain/dist")
    local api_backend=$(read_input "API backend (або '-' щоб пропустити)" "localhost:3000")
    local api_prefix="/api"
    if [ "$api_backend" != "-" ]; then
        api_prefix=$(read_input "API prefix" "/api")
    fi
    
    ask_common_options "$domain"
    
    local server_name=$(get_server_name "$domain")
    local listen=$(get_listen_directives)
    
    local api_location=""
    if [ "$api_backend" != "-" ]; then
        api_location="
    # API проксі
    location $api_prefix/ {
        proxy_pass http://$api_backend;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }"
    fi
    
    local config="# SPA конфігурація для: $domain
# Згенеровано: $(date)
$(generate_http_redirect "$domain")
$(generate_www_redirect_block "$domain")

server {
    $listen
    $(generate_ssl_block "$domain")
    
    server_name $server_name;
    root $root_path;
    index index.html;
    
    # Логи
    access_log /var/log/nginx/${domain}_access.log;
    error_log /var/log/nginx/${domain}_error.log;
    
    # Security headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;
    $(generate_gzip_block)
    $(generate_cache_block)
    $api_location
    
    # SPA fallback - всі маршрути на index.html
    location / {
        try_files \$uri \$uri/ /index.html;
    }
    
    # Не кешувати index.html
    location = /index.html {
        expires -1;
        add_header Cache-Control "no-store, no-cache, must-revalidate";
    }
}"

    save_config "${domain}.conf" "$config"
}

# ============================================
# Головне меню
# ============================================

main() {
    create_output_dir
    
    while true; do
        print_header
        print_menu
        
        echo -ne "${BLUE}Ваш вибір${NC}: "
        read choice
        
        case $choice in
            1) generate_static_site ;;
            2) generate_reverse_proxy ;;
            3) generate_php_fpm ;;
            4) generate_nodejs ;;
            5) generate_load_balancer ;;
            6) generate_websocket ;;
            7) generate_spa ;;
            0) 
                echo -e "\n${GREEN}До побачення! 👋${NC}\n"
                exit 0 
                ;;
            *)
                echo -e "\n${RED}Невірний вибір. Спробуйте ще раз.${NC}"
                sleep 1
                continue
                ;;
        esac
        
        echo ""
        if ! confirm "Створити ще один конфіг?"; then
            echo -e "\n${GREEN}Усі конфіги збережено в: ${CYAN}$OUTPUT_DIR${NC}\n"
            echo -e "${YELLOW}Інструкція по встановленню:${NC}"
            echo -e "  ${CYAN}1.${NC} sudo cp $OUTPUT_DIR/*.conf /etc/nginx/sites-available/"
            echo -e "  ${CYAN}2.${NC} sudo ln -s /etc/nginx/sites-available/your.conf /etc/nginx/sites-enabled/"
            echo -e "  ${CYAN}3.${NC} sudo nginx -t"
            echo -e "  ${CYAN}4.${NC} sudo systemctl reload nginx"
            echo -e "\n${YELLOW}Для SSL (Let's Encrypt):${NC}"
            echo -e "  ${CYAN}sudo certbot --nginx -d yourdomain.com${NC}\n"
            exit 0
        fi
    done
}

# Запуск
main "$@"
