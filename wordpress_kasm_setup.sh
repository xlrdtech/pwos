#!/bin/bash
# WordPress with Kasm Integration for Public Access

set -e

DOMAIN="yourdomain.com"  # Change this
EMAIL="your@email.com"    # Change this
WP_DB_PASS=$(openssl rand -base64 32)
WP_ADMIN_PASS=$(openssl rand -base64 32)

echo "======================================"
echo "WordPress + Kasm Public Setup"
echo "======================================"

# Create directory structure
sudo mkdir -p /var/www/wordpress-kasm/{wordpress,mysql,nginx}

# Create docker-compose for WordPress
cat > /var/www/wordpress-kasm/docker-compose.yml <<EOF
version: '3.8'

services:
  mysql:
    image: mysql:8.0
    container_name: wp_mysql
    restart: unless-stopped
    environment:
      MYSQL_ROOT_PASSWORD: ${WP_DB_PASS}
      MYSQL_DATABASE: wordpress
      MYSQL_USER: wpuser
      MYSQL_PASSWORD: ${WP_DB_PASS}
    volumes:
      - ./mysql:/var/lib/mysql
    networks:
      - wp_network

  wordpress:
    image: wordpress:latest
    container_name: wp_wordpress
    restart: unless-stopped
    depends_on:
      - mysql
    environment:
      WORDPRESS_DB_HOST: mysql:3306
      WORDPRESS_DB_USER: wpuser
      WORDPRESS_DB_PASSWORD: ${WP_DB_PASS}
      WORDPRESS_DB_NAME: wordpress
    volumes:
      - ./wordpress:/var/www/html
    networks:
      - wp_network
    ports:
      - "8080:80"

networks:
  wp_network:
    driver: bridge
EOF

# Start WordPress
cd /var/www/wordpress-kasm
docker-compose up -d

echo "Waiting for WordPress to initialize..."
sleep 30

# Install WordPress via WP-CLI
docker run -it --rm \
    --volumes-from wp_wordpress \
    --network container:wp_wordpress \
    wordpress:cli \
    wp core install \
    --url="https://${DOMAIN}" \
    --title="Remote macOS Desktop" \
    --admin_user="admin" \
    --admin_password="${WP_ADMIN_PASS}" \
    --admin_email="${EMAIL}"

echo ""
echo "======================================"
echo "WordPress Admin Credentials:"
echo "Username: admin"
echo "Password: ${WP_ADMIN_PASS}"
echo "======================================"
echo ""

# Create custom WordPress plugin for Kasm embedding
cat > /var/www/wordpress-kasm/wordpress/wp-content/plugins/kasm-embed.php <<'PHPEOF'
<?php
/**
 * Plugin Name: Kasm Workspace Embed
 * Description: Embeds Kasm Workspaces with authentication
 * Version: 1.0
 */

// Shortcode for embedding Kasm
function kasm_embed_shortcode($atts) {
    $atts = shortcode_atts(array(
        'url' => 'https://kasm.local',
        'width' => '100%',
        'height' => '800px',
        'workspace' => 'macos-sequoia'
    ), $atts);
    
    // Generate Kasm session (requires API token)
    $kasm_api_token = get_option('kasm_api_token');
    $kasm_api_secret = get_option('kasm_api_secret');
    
    if (!$kasm_api_token || !$kasm_api_secret) {
        return '<p>Kasm API credentials not configured. Please configure in Settings.</p>';
    }
    
    // Create Kasm session via API
    $session_url = kasm_create_session($atts['url'], $kasm_api_token, $kasm_api_secret, $atts['workspace']);
    
    if (!$session_url) {
        return '<p>Failed to create Kasm session.</p>';
    }
    
    $iframe = sprintf(
        '<iframe src="%s" width="%s" height="%s" style="border:none;" allow="clipboard-read; clipboard-write; fullscreen"></iframe>',
        esc_url($session_url),
        esc_attr($atts['width']),
        esc_attr($atts['height'])
    );
    
    return $iframe;
}
add_shortcode('kasm_embed', 'kasm_embed_shortcode');

// Function to create Kasm session
function kasm_create_session($kasm_url, $api_token, $api_secret, $workspace_id) {
    $endpoint = rtrim($kasm_url, '/') . '/api/public/request_kasm';
    
    $payload = array(
        'api_key' => $api_token,
        'api_key_secret' => $api_secret,
        'image' => $workspace_id,
        'enable_sharing' => true
    );
    
    $response = wp_remote_post($endpoint, array(
        'headers' => array('Content-Type' => 'application/json'),
        'body' => json_encode($payload),
        'timeout' => 30
    ));
    
    if (is_wp_error($response)) {
        return false;
    }
    
    $body = json_decode(wp_remote_retrieve_body($response), true);
    
    if (isset($body['kasm_url'])) {
        return $body['kasm_url'];
    }
    
    return false;
}

// Add settings page
function kasm_settings_page() {
    add_options_page(
        'Kasm Settings',
        'Kasm Settings',
        'manage_options',
        'kasm-settings',
        'kasm_settings_page_html'
    );
}
add_action('admin_menu', 'kasm_settings_page');

function kasm_settings_page_html() {
    if (!current_user_can('manage_options')) {
        return;
    }
    
    if (isset($_POST['kasm_api_token'])) {
        update_option('kasm_api_token', sanitize_text_field($_POST['kasm_api_token']));
        update_option('kasm_api_secret', sanitize_text_field($_POST['kasm_api_secret']));
        echo '<div class="updated"><p>Settings saved!</p></div>';
    }
    
    $api_token = get_option('kasm_api_token', '');
    $api_secret = get_option('kasm_api_secret', '');
    
    ?>
    <div class="wrap">
        <h1>Kasm Settings</h1>
        <form method="post">
            <table class="form-table">
                <tr>
                    <th><label for="kasm_api_token">API Token</label></th>
                    <td><input type="text" id="kasm_api_token" name="kasm_api_token" value="<?php echo esc_attr($api_token); ?>" class="regular-text" /></td>
                </tr>
                <tr>
                    <th><label for="kasm_api_secret">API Secret</label></th>
                    <td><input type="password" id="kasm_api_secret" name="kasm_api_secret" value="<?php echo esc_attr($api_secret); ?>" class="regular-text" /></td>
                </tr>
            </table>
            <?php submit_button(); ?>
        </form>
        <hr>
        <h2>Usage</h2>
        <p>Use this shortcode in any page or post:</p>
        <code>[kasm_embed url="https://your-kasm-url.com" workspace="macos-sequoia" width="100%" height="800px"]</code>
    </div>
    <?php
}
PHPEOF

# Activate the plugin
docker exec wp_wordpress wp plugin activate kasm-embed --allow-root

echo "Kasm embed plugin installed and activated!"
