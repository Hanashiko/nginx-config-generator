# 🔧 Nginx Config Generator

Інтерактивний bash-скрипт для швидкої генерації конфігураційних файлів Nginx. Підтримує різні типи сайтів та додатків з гнучким налаштуванням SSL, редіректів, стиснення та кешування.

![Bash](https://img.shields.io/badge/Bash-5.0+-green.svg)
![Nginx](https://img.shields.io/badge/Nginx-1.18+-blue.svg)
![License](https://img.shields.io/badge/License-MIT-yellow.svg)

## 📋 Можливості

- **7 типів конфігурацій** — статичні сайти, reverse proxy, PHP-FPM, Node.js, load balancer, WebSocket, SPA
- **SSL/TLS** — готові конфіги для Let's Encrypt з HSTS
- **Редіректи** — HTTP→HTTPS, www↔non-www
- **Gzip стиснення** — оптимізовані налаштування для веб-контенту
- **Кешування** — налаштовуваний термін для статичних файлів
- **Кольоровий інтерфейс** — зручна навігація в терміналі

## 🚀 Встановлення

```bash
# Клонувати репозиторій
git clone https://github.com/your-username/nginx-config-generator.git
cd nginx-config-generator

# Зробити скрипт виконуваним
chmod +x nginx-config-generator.sh

# Запустити
./nginx-config-generator.sh
```

Або одною командою:

```bash
curl -sL https://raw.githubusercontent.com/your-username/nginx-config-generator/main/nginx-config-generator.sh -o nginx-config-generator.sh && chmod +x nginx-config-generator.sh && ./nginx-config-generator.sh
```

## 📖 Використання

### Інтерактивний режим

```bash
./nginx-config-generator.sh
```

Скрипт покаже меню з доступними типами конфігурацій:

```
╔════════════════════════════════════════════╗
║   🔧 Nginx Config Generator v2.0 🔧        ║
╚════════════════════════════════════════════╝

Оберіть тип конфігурації:

  1) Статичний сайт (HTML/CSS/JS)
  2) Reverse Proxy (проксі на бекенд)
  3) PHP-FPM сайт (Laravel, WordPress тощо)
  4) Node.js додаток
  5) Load Balancer (балансувальник)
  6) WebSocket проксі
  7) SPA (Single Page Application)
  0) Вихід
```

### Зміна директорії для конфігів

```bash
OUTPUT_DIR=/etc/nginx/sites-available ./nginx-config-generator.sh
```

## 🎯 Типи конфігурацій

### 1. Статичний сайт

Для звичайних HTML/CSS/JS сайтів.

**Запитує:**
- Домен
- Шлях до файлів

**Включає:**
- Базову конфігурацію з `try_files`
- Заборону доступу до прихованих файлів (`.htaccess`, `.git` тощо)

---

### 2. Reverse Proxy

Проксіювання запитів на бекенд-сервер.

**Запитує:**
- Домен
- Backend хост та порт
- Підтримка WebSocket (опційно)

**Включає:**
- Upstream з keepalive
- Проксі-заголовки (`X-Real-IP`, `X-Forwarded-For`, `X-Forwarded-Proto`)
- Налаштування таймаутів
- WebSocket підтримку (якщо обрано)

---

### 3. PHP-FPM

Для PHP-додатків: Laravel, Symfony, WordPress тощо.

**Запитує:**
- Домен
- Шлях до файлів
- PHP-FPM сокет
- Чи це Laravel/Symfony проект

**Включає:**
- FastCGI конфігурацію
- Оптимізовані буфери для PHP
- Заборону доступу до чутливих файлів (`.env`, `composer.json`)
- Підтримку pretty URLs для Laravel/Symfony

---

### 4. Node.js

Для Node.js/Express/Fastify додатків.

**Запитує:**
- Домен
- Node.js порт
- Шлях до статичних файлів (опційно)

**Включає:**
- Upstream з keepalive
- WebSocket підтримку за замовчуванням
- Окремий location для статики (якщо вказано)

---

### 5. Load Balancer

Балансування навантаження між кількома серверами.

**Запитує:**
- Домен
- Кількість бекендів
- Алгоритм балансування
- Адреси та ваги бекендів

**Алгоритми:**
- **Round Robin** — запити по черзі
- **Least Connections** — на сервер з найменшою кількістю з'єднань
- **IP Hash** — прив'язка клієнта до сервера за IP

**Включає:**
- Health check endpoint (`/health`)
- Автоматичний failover при помилках

---

### 6. WebSocket Proxy

Для WebSocket серверів (Socket.io, ws тощо).

**Запитує:**
- Домен
- WebSocket порт
- WebSocket шлях

**Включає:**
- Правильні заголовки для WebSocket (`Upgrade`, `Connection`)
- Збільшені таймаути (1 година) для довгих з'єднань
- Map для `$connection_upgrade`

---

### 7. SPA (Single Page Application)

Для React, Vue, Angular додатків.

**Запитує:**
- Домен
- Шлях до build-директорії
- API backend (опційно)
- API prefix

**Включає:**
- Fallback на `index.html` для клієнтського роутингу
- Заборону кешування `index.html`
- Security headers (X-Frame-Options, X-Content-Type-Options тощо)
- Проксі для API (якщо вказано)

## ⚙️ Спільні опції

Після вибору типу конфігурації та введення основних даних, скрипт запитає про додаткові опції:

### SSL (Let's Encrypt)

```
Додати SSL (Let's Encrypt)? [y/N]: y
```

Додає:
- `listen 443 ssl http2`
- Шляхи до сертифікатів Let's Encrypt
- Сучасні SSL протоколи (TLSv1.2, TLSv1.3)
- Безпечні шифри
- HSTS заголовок

### Редірект HTTP → HTTPS

```
Редірект HTTP → HTTPS? [y/N]: y
```

Створює окремий `server` блок для редіректу з порту 80 на 443.

### Редірект www

```
Редірект www:
  0) Без редіректу
  1) www → non-www (example.com)
  2) non-www → www (www.example.com)
Оберіть [0]: 1
```

Створює окремий `server` блок для редіректу www-версії домену.

### Gzip стиснення

```
Увімкнути gzip стиснення? [y/N]: y
```

Додає стиснення для:
- `text/plain`, `text/css`, `text/xml`, `text/javascript`
- `application/javascript`, `application/json`, `application/xml`
- `font/woff`, `font/woff2`, `image/svg+xml`

### Кешування статики

```
Увімкнути кешування статики? [y/N]: y
Термін кешування (днів) [30]: 60
```

Додає кешування для:
- **Зображення** (jpg, png, gif, ico, webp, avif) — immutable
- **CSS/JS** — public
- **Шрифти** (woff, woff2, ttf, otf, eot, svg) — immutable

## 📁 Структура згенерованого конфігу

Приклад для статичного сайту з усіма опціями:

```nginx
# Конфігурація для статичного сайту: example.com
# Згенеровано: Sun Jan 18 15:00:00 UTC 2026

# Редірект HTTP → HTTPS
server {
    listen 80;
    server_name example.com;
    return 301 https://$host$request_uri;
}

# Редірект www → non-www
server {
    listen 80;
    listen 443 ssl http2;
    server_name www.example.com;
    ssl_certificate /etc/letsencrypt/live/example.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/example.com/privkey.pem;
    return 301 $scheme://example.com$request_uri;
}

server {
    listen 443 ssl http2;
    ssl_certificate /etc/letsencrypt/live/example.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/example.com/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    # ... інші SSL налаштування
    
    server_name example.com;
    root /var/www/example.com/public;
    index index.html index.htm;
    
    # Gzip стиснення
    gzip on;
    gzip_vary on;
    # ... інші gzip налаштування
    
    # Кешування статичних файлів
    location ~* \.(jpg|jpeg|png|gif|ico|webp|avif)$ {
        expires 30d;
        add_header Cache-Control "public, immutable";
    }
    # ... інші location для кешування
    
    location / {
        try_files $uri $uri/ =404;
    }
    
    location ~ /\. {
        deny all;
    }
}
```

## 🔧 Встановлення конфігів

Після генерації скрипт покаже інструкцію:

```bash
# 1. Скопіювати конфіг
sudo cp ./nginx-configs/example.com.conf /etc/nginx/sites-available/

# 2. Створити симлінк
sudo ln -s /etc/nginx/sites-available/example.com.conf /etc/nginx/sites-enabled/

# 3. Перевірити синтаксис
sudo nginx -t

# 4. Перезавантажити Nginx
sudo systemctl reload nginx
```

### Отримання SSL сертифікату

```bash
# Встановити Certbot (якщо ще не встановлено)
sudo apt install certbot python3-certbot-nginx

# Отримати сертифікат
sudo certbot --nginx -d example.com -d www.example.com

# Автоматичне оновлення (зазвичай налаштовується автоматично)
sudo certbot renew --dry-run
```

## 🤝 Внесок

Pull requests вітаються! Для великих змін спочатку відкрийте issue для обговорення.

1. Fork репозиторію
2. Створіть гілку (`git checkout -b feature/awesome-feature`)
3. Commit змін (`git commit -m 'Add awesome feature'`)
4. Push в гілку (`git push origin feature/awesome-feature`)
5. Відкрийте Pull Request

## 📝 TODO

- [ ] Підтримка конфігурацій для streams (TCP/UDP proxy)
- [ ] Rate limiting опція
- [ ] Підтримка Cloudflare (real IP)
- [ ] Генерація docker-compose.yml з Nginx
- [ ] Підтримка кількох доменів в одному конфігу
- [ ] Шаблони для популярних CMS (WordPress, Drupal, Magento)

## 📄 Ліцензія

MIT License. Див. файл [LICENSE](LICENSE) для деталей.

## 👤 Автор

Створено з ❤️ для спрощення роботи з Nginx.

---

⭐ Якщо проект корисний — поставте зірку!
