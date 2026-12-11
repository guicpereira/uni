insert into 2026_bd_lei.ficha7 (aluno,idresposta,resposta)
values(27226,,'')


CREATE TABLE Categoria (
  id_categoria INT PRIMARY KEY AUTO_INCREMENT,
  designacao   VARCHAR(60) NOT NULL,
  fotografia   VARCHAR(255)
)

CREATE TABLE Equipamento (
  id_equipamento INT PRIMARY KEY AUTO_INCREMENT,
  designacao     VARCHAR(80) NOT NULL,
  modelo         VARCHAR(40) NOT NULL,
  preco          DECIMAL(10,2) NOT NULL CHECK (preco >= 0),
  fotografia     VARCHAR(255),
  familia        ENUM("Madeira","Ferro") NOT NULL,
  id_categoria   INT NOT NULL,
  FOREIGN KEY (id_categoria) REFERENCES Categoria(id_categoria)
)

CREATE TABLE Exemplar (
  num_serie      VARCHAR(30) PRIMARY KEY,
  id_equipamento INT NOT NULL,
  FOREIGN KEY (id_equipamento) REFERENCES Equipamento(id_equipamento)
)

CREATE TABLE Cliente (
  num_cliente  INT PRIMARY KEY AUTO_INCREMENT,
  nome         VARCHAR(100) NOT NULL,
  rua          VARCHAR(100),
  num_porta    VARCHAR(10),
  cod_postal   CHAR(8),
  tipo_cliente ENUM("Particular","Institucional") NOT NULL
)

CREATE TABLE Particular (
  num_cliente INT PRIMARY KEY,
  nif         CHAR(9) NOT NULL UNIQUE,
  FOREIGN KEY (num_cliente) REFERENCES Cliente(num_cliente) ON DELETE CASCADE
)

CREATE TABLE Institucional (
  num_cliente      INT PRIMARY KEY,
  npc              CHAR(9) NOT NULL UNIQUE,
  volume_negocios  DECIMAL(15,2),
  FOREIGN KEY (num_cliente) REFERENCES Cliente(num_cliente) ON DELETE CASCADE
)

CREATE TABLE Telemovel_Cliente (
  num_cliente INT,
  telemovel   CHAR(9),
  PRIMARY KEY (num_cliente, telemovel),
  FOREIGN KEY (num_cliente) REFERENCES Cliente(num_cliente) ON DELETE CASCADE
)

CREATE TABLE Email_Cliente (
  num_cliente INT,
  email       VARCHAR(100),
  PRIMARY KEY (num_cliente, email),
  FOREIGN KEY (num_cliente) REFERENCES Cliente(num_cliente) ON DELETE CASCADE
)

CREATE TABLE Venda (
  num_serie   VARCHAR(30) PRIMARY KEY,
  num_cliente INT NOT NULL,
  data_venda  DATE NOT NULL,
  FOREIGN KEY (num_serie) REFERENCES Exemplar(num_serie),
  FOREIGN KEY (num_cliente) REFERENCES Cliente(num_cliente)
)

CREATE TABLE Armazem (
  nome              VARCHAR(60) PRIMARY KEY,
  nome_responsavel  VARCHAR(100) NOT NULL
)

CREATE TABLE Armazenado (
  num_serie    VARCHAR(30) PRIMARY KEY,
  nome_armazem VARCHAR(60) NOT NULL,
  estante      VARCHAR(10) NOT NULL,
  prateleira   VARCHAR(10) NOT NULL,
  FOREIGN KEY (num_serie) REFERENCES Exemplar(num_serie),
  FOREIGN KEY (nome_armazem) REFERENCES Armazem(nome)
)
