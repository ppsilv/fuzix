extern void sddrive_tx_byte(uint8_t b);
extern void sdmoto_tx_byte(uint8_t b);
extern void sdmo_tx_byte(uint8_t b);
extern uint8_t sddrive_rx_byte(void);
extern uint8_t sdmoto_rx_byte(void);
extern uint8_t sdmo_rx_byte(void);
extern void sddrive_tx_sector(uint8_t *p);
extern void sdmoto_tx_sector(uint8_t *p);
extern void sdmo_tx_sector(uint8_t *p);
extern void sddrive_rx_sector(uint8_t *p);
extern void sdmoto_rx_sector(uint8_t *p);
extern void sdmo_rx_sector(uint8_t *p);

